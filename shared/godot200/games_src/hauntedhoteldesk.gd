extends "res://scripts/game_base.gd"
## Haunted Hotel Desk — portrait 720x1280. Memorize which room each ghost
## booked, then hand the ghost at the front of the queue the right key.
## Clear 5 nights; 3 wrong keys and the guests check out angry.

var night: int = 1
var strikes: int = 0
var phase: String = "memorize"  # memorize | serve | done
var phase_t: float = 0.0
var ghosts: Array = []          # {name, room, tag, tint, hat, served}
var queue: Array = []           # ghost indices, front first
var keys: Array = []            # {room, tag, used}
var served_count: int = 0
var msg: String = ""
var msg_t: float = 0.0
var shake_t: float = 0.0
var happy_t: float = 0.0
var sparkles: Array = []        # {pos, t}
var last_served: int = -1

const NAMES := ["BOO", "MISTY", "CASPERA", "WISP", "MOONIE", "SHADOW", "PEARL", "ECHO"]
const HAT_NAMES := ["top hat", "bow", "crown", "cap", "flower", "horns", "halo", "scarf"]

func meta() -> Dictionary:
	return {"title": "Haunted Hotel Desk", "tagline": "Memorize the bookings. Mind the ghosts.",
		"howto": ["Memorize each ghost's room number and key colour.",
			"Then the ghosts queue up - serve the front ghost first.",
			"Tap the matching key on the key rack.",
			"Clear 5 nights. Three wrong keys ends your shift!"],
		"bg": Color(0.13, 0.10, 0.28), "accent": Color(0.65, 0.90, 1.0), "accent2": Color(1.0, 0.80, 0.35)}

func start_game() -> void:
	night = 1
	strikes = 0
	_load_night()

func _ghost_count() -> int:
	return [3, 3, 4, 4, 5][night - 1]

func _memorize_time() -> float:
	return [9.0, 8.0, 8.0, 7.0, 6.0][night - 1]

func tag_color(i: int) -> Color:
	var cols := [Color(0.95, 0.35, 0.40), Color(0.30, 0.75, 0.95), Color(0.45, 0.90, 0.50),
		Color(1.0, 0.75, 0.25), Color(0.80, 0.50, 0.98), Color(1.0, 0.55, 0.80)]
	return cols[i % cols.size()]

func ghost_tint(i: int) -> Color:
	var cols := [Color(0.92, 0.96, 1.0), Color(0.78, 0.95, 0.90), Color(0.98, 0.88, 0.95),
		Color(0.85, 0.90, 1.0), Color(1.0, 0.95, 0.82), Color(0.88, 1.0, 0.85)]
	return cols[i % cols.size()]

func _shuffle(arr: Array, lrng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := lrng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

func _load_night() -> void:
	phase = "memorize"
	phase_t = _memorize_time()
	served_count = 0
	shake_t = 0.0
	happy_t = 0.0
	last_served = -1
	sparkles = []
	var lrng := RandomNumberGenerator.new()
	lrng.seed = 4100 + night * 977
	var count := _ghost_count()
	var name_idx: Array = []
	var hat_idx: Array = []
	var tag_idx: Array = []
	for i in range(8):
		name_idx.append(i)
		hat_idx.append(i)
	for i in range(6):
		tag_idx.append(i)
	_shuffle(name_idx, lrng)
	_shuffle(hat_idx, lrng)
	_shuffle(tag_idx, lrng)
	var rooms: Array = []
	while rooms.size() < count:
		var room: int = night * 100 + lrng.randi_range(1, 24)
		if not rooms.has(room):
			rooms.append(room)
	ghosts = []
	for i in range(count):
		ghosts.append({"name": NAMES[name_idx[i]], "room": rooms[i], "tag": tag_idx[i],
			"tint": i, "hat": hat_idx[i], "served": false})
	queue = []
	for i in range(count):
		queue.append(i)
	keys = []
	for i in range(count):
		keys.append({"room": rooms[i], "tag": tag_idx[i], "used": false})
	_shuffle(keys, lrng)
	msg = "Night %d: memorize %d bookings!" % [night, count]
	msg_t = 3.0
	_update_hud()

func _update_hud() -> void:
	ctx.set_hud("NIGHT %d/5   STRIKES %d/3" % [night, strikes])

func _begin_serve() -> void:
	if phase != "memorize":
		return
	phase = "serve"
	var lrng := RandomNumberGenerator.new()
	lrng.seed = 8800 + night * 613
	_shuffle(queue, lrng)
	# guarantee the queue order differs from memorize order when possible
	if queue.size() > 1 and int(queue[0]) == 0 and int(queue[1]) == 1:
		var tmp = queue[0]
		queue[0] = queue[1]
		queue[1] = tmp
	msg = "Who is first? Tap their key!"
	msg_t = 2.6
	ctx.sfx("pop")

func front_ghost() -> int:
	if queue.is_empty():
		return -1
	return int(queue[0])

func key_rect(i: int) -> Rect2:
	var n := maxi(keys.size(), 1)
	var w := minf(132.0, 656.0 / float(n) - 12.0)
	var total := n * w + (n - 1) * 12.0
	var x := 360.0 - total * 0.5 + i * (w + 12.0)
	return Rect2(x, 1044, w, 176)

func _add_sparkles(p: Vector2, n: int) -> void:
	for i in range(n):
		sparkles.append({"pos": p + Vector2(rng.randf_range(-60, 60), rng.randf_range(-70, 30)), "t": 0.0})

func choose_key(i: int) -> bool:
	if phase != "serve" or i < 0 or i >= keys.size():
		return false
	var k: Dictionary = keys[i]
	if k.used:
		return false
	var gi := front_ghost()
	if gi < 0:
		return false
	var g: Dictionary = ghosts[gi]
	if int(k.room) == int(g.room):
		k["used"] = true
		keys[i] = k
		g["served"] = true
		ghosts[gi] = g
		queue.remove_at(0)
		served_count += 1
		last_served = gi
		happy_t = 0.9
		ctx.add_score(150 + night * 25)
		ctx.sfx("coin")
		ctx.sfx("good", 1.1)
		_add_sparkles(Vector2(360, 520), 8)
		if queue.is_empty():
			_night_done()
		else:
			var ng: Dictionary = ghosts[front_ghost()]
			msg = "Correct! Next guest: %s." % ng.name
			msg_t = 2.0
		return true
	strikes += 1
	shake_t = 0.5
	ctx.sfx("bad")
	ctx.sfx("hurt")
	msg = "Wrong key! %s is not in room %d." % [g.name, int(k.room)]
	msg_t = 2.4
	_update_hud()
	if strikes >= 3:
		ctx.end_game(false, "THE GUESTS CHECKED OUT!")
	return false

func _night_done() -> void:
	var bonus := 250 + night * 100
	ctx.add_score(bonus)
	ctx.sfx("win")
	phase = "done"
	phase_t = 1.8
	msg = "Night %d complete! Bonus +%d" % [night, bonus]
	msg_t = 1.8
	_add_sparkles(Vector2(360, 480), 16)

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	if shake_t > 0.0:
		shake_t -= delta
	if happy_t > 0.0:
		happy_t -= delta
	var kept: Array = []
	for sp in sparkles:
		var d: Dictionary = sp
		d["t"] = float(d.t) + delta
		if float(d.t) < 0.8:
			kept.append(d)
	sparkles = kept
	if phase == "memorize":
		phase_t -= delta
		if phase_t <= 0.0:
			_begin_serve()
	elif phase == "done":
		phase_t -= delta
		if phase_t <= 0.0:
			night += 1
			if night > 5:
				ctx.end_game(true, "FIVE-STAR HAUNTED HOTEL!")
			else:
				_load_night()

func handle_input(event: InputEvent) -> void:
	if not is_press(event):
		return
	var p := press_pos(event)
	if phase == "memorize":
		# tapping during memorize is allowed to start early once ready
		if phase_t < _memorize_time() - 1.5:
			_begin_serve()
		return
	if phase != "serve":
		return
	for i in range(keys.size()):
		if key_rect(i).has_point(p):
			choose_key(i)
			return

func smoke_exercise() -> Dictionary:
	# skip memorize, then hand the front ghost its correct key
	_begin_serve()
	var gi := front_ghost()
	if gi < 0:
		return {"ok": false}
	var g: Dictionary = ghosts[gi]
	var key_i := -1
	for i in range(keys.size()):
		var k: Dictionary = keys[i]
		if int(k.room) == int(g.room) and not k.used:
			key_i = i
	if key_i < 0:
		return {"ok": false}
	var before_score: int = ctx.score
	var before_served := served_count
	var ok_press := choose_key(key_i)
	var ok: bool = ok_press and served_count == before_served + 1 and ctx.score > before_score
	return {"ok": ok, "served": served_count, "night": night, "score": ctx.score}

# --- drawing ---
func _draw_ghost(center: Vector2, s: float, gi: int, happy: bool) -> void:
	var g: Dictionary = ghosts[gi]
	var tint := ghost_tint(int(g.tint))
	var bob := sin(time * 2.2 + gi * 1.9) * 8.0 * s
	var c := center + Vector2(0, bob)
	# soft glow + body (rounded head, wavy tail)
	circ(c, 86.0 * s, Color(0.75, 0.88, 1.0, 0.16))
	var pts := PackedVector2Array()
	for i in range(25):
		var a := PI + PI * float(i) / 24.0
		pts.append(c + Vector2(cos(a) * 62.0, sin(a) * 70.0 - 6.0) * s)
	for i in range(9):
		var x := 62.0 - float(i) * 15.5
		var y := 78.0 + (14.0 if i % 2 == 0 else -4.0)
		pts.append(c + Vector2(x, y) * s)
	draw_colored_polygon(pts, Color(tint, 0.94))
	# belly shading + cheeks
	circ(c + Vector2(0, 34) * s, 40.0 * s, Color(1, 1, 1, 0.35))
	circ(c + Vector2(-38, 6) * s, 11.0 * s, Color(1.0, 0.62, 0.70, 0.65))
	circ(c + Vector2(38, 6) * s, 11.0 * s, Color(1.0, 0.62, 0.70, 0.65))
	# eyes + mouth
	var blink := fmod(time + gi * 0.7, 3.9) < 0.12
	for ex in [-22.0, 22.0]:
		var eye := c + Vector2(ex, -18) * s
		if happy:
			draw_arc(eye + Vector2(0, 5) * s, 11.0 * s, PI * 1.08, PI * 1.92, 18,
				Color(0.16, 0.14, 0.30), 4.5 * s, true)
		elif blink:
			draw_line(eye + Vector2(-9, 0) * s, eye + Vector2(9, 0) * s,
				Color(0.16, 0.14, 0.30), 4.0 * s, true)
		else:
			circ(eye, 10.0 * s, Color(0.16, 0.14, 0.30))
			circ(eye + Vector2(-3, -3) * s, 3.5 * s, Color.WHITE)
	if happy:
		draw_arc(c + Vector2(0, 8) * s, 16.0 * s, PI * 0.12, PI * 0.88, 20,
			Color(0.16, 0.14, 0.30), 4.5 * s, true)
	else:
		circ(c + Vector2(0, 14) * s, 8.0 * s, Color(0.30, 0.22, 0.45))
	# little arms
	draw_line(c + Vector2(-58, 22) * s, c + Vector2(-84, 2 + sin(time * 3.0 + gi) * 7.0) * s,
		Color(tint, 0.94), 15.0 * s, true)
	draw_line(c + Vector2(58, 22) * s, c + Vector2(84, 2 + cos(time * 3.0 + gi) * 7.0) * s,
		Color(tint, 0.94), 15.0 * s, true)
	_draw_hat(c, s, int(g.hat))

func _draw_hat(c: Vector2, s: float, hat: int) -> void:
	var top := c + Vector2(0, -72) * s
	match hat % 8:
		0:  # top hat
			rr(Rect2(top + Vector2(-52, 6) * s, Vector2(104, 14) * s), Color(0.16, 0.14, 0.30), 6)
			rr(Rect2(top + Vector2(-34, -52) * s, Vector2(68, 62) * s), Color(0.20, 0.18, 0.38), 8)
			rr(Rect2(top + Vector2(-34, -16) * s, Vector2(68, 14) * s), Color(0.85, 0.30, 0.40), 4)
		1:  # bow
			draw_colored_polygon(PackedVector2Array([top, top + Vector2(-42, -24) * s,
				top + Vector2(-42, 16) * s]), Color(0.98, 0.45, 0.70))
			draw_colored_polygon(PackedVector2Array([top, top + Vector2(42, -24) * s,
				top + Vector2(42, 16) * s]), Color(0.98, 0.45, 0.70))
			circ(top, 11.0 * s, Color(0.85, 0.25, 0.50))
		2:  # crown
			draw_colored_polygon(PackedVector2Array([top + Vector2(-40, 12) * s,
				top + Vector2(-40, -26) * s, top + Vector2(-18, -4) * s, top + Vector2(0, -34) * s,
				top + Vector2(18, -4) * s, top + Vector2(40, -26) * s, top + Vector2(40, 12) * s]),
				Color(1.0, 0.80, 0.25))
			circ(top + Vector2(0, 0), 7.0 * s, Color(0.90, 0.30, 0.40))
		3:  # cap
			draw_arc(top + Vector2(0, 10) * s, 40.0 * s, PI, TAU, 24, Color(0.30, 0.70, 0.95), 22.0 * s, true)
			rr(Rect2(top + Vector2(8, 2) * s, Vector2(58, 12) * s), Color(0.20, 0.55, 0.85), 6)
		4:  # flower
			for i in range(6):
				var a := TAU * float(i) / 6.0
				circ(top + Vector2(30, -8) * s + Vector2(cos(a), sin(a)) * 14.0 * s,
					11.0 * s, Color(1.0, 0.62, 0.82))
			circ(top + Vector2(30, -8) * s, 9.0 * s, Color(1.0, 0.85, 0.30))
		5:  # horns
			draw_colored_polygon(PackedVector2Array([top + Vector2(-44, 8) * s,
				top + Vector2(-62, -34) * s, top + Vector2(-20, -12) * s]), Color(0.95, 0.40, 0.35))
			draw_colored_polygon(PackedVector2Array([top + Vector2(44, 8) * s,
				top + Vector2(62, -34) * s, top + Vector2(20, -12) * s]), Color(0.95, 0.40, 0.35))
		6:  # halo
			draw_arc(top + Vector2(0, -26) * s, 34.0 * s, 0, TAU, 32, Color(1.0, 0.88, 0.40), 7.0 * s, true)
		_:  # scarf
			rr(Rect2(c + Vector2(-46, 34) * s, Vector2(92, 22) * s), Color(0.40, 0.85, 0.55), 10)
			rr(Rect2(c + Vector2(22, 50) * s, Vector2(24, 46) * s), Color(0.32, 0.72, 0.46), 8)

func _draw_key(i: int) -> void:
	var k: Dictionary = keys[i]
	var rect := key_rect(i)
	var used: bool = k.used
	rr(rect, Color(0.22, 0.18, 0.42, 0.92) if not used else Color(0.16, 0.14, 0.30, 0.55), 20)
	rr_outline(rect, Color(1.0, 0.85, 0.45, 0.8 if not used else 0.25), 20, 3)
	var c := rect.get_center()
	var gold := Color(1.0, 0.82, 0.35) if not used else Color(0.55, 0.52, 0.45)
	# key bow + shaft + teeth
	ring(c + Vector2(0, -52), 26, gold, 11.0)
	draw_line(c + Vector2(0, -28), c + Vector2(0, 34), gold, 13.0, true)
	draw_line(c + Vector2(0, 16), c + Vector2(24, 16), gold, 10.0, true)
	draw_line(c + Vector2(0, 34), c + Vector2(20, 34), gold, 10.0, true)
	# coloured tag with room number
	var tag := tag_color(int(k.tag))
	if used:
		tag = tag.darkened(0.55)
	rr(Rect2(c + Vector2(-46, 44), Vector2(92, 44)), tag, 12)
	circ(c + Vector2(-34, 52), 5, Color(0.16, 0.14, 0.30))
	txt(str(int(k.room)), c.x + 4, c.y + 78, 34, Color(0.14, 0.12, 0.28), 90)
	if used:
		draw_line(rect.position + Vector2(14, 14), rect.position + rect.size - Vector2(14, 14),
			Color(1, 1, 1, 0.35), 6.0, true)

func _draw() -> void:
	grad_bg(Color(0.16, 0.13, 0.38), Color(0.08, 0.07, 0.22))
	# wallpaper stripes + stars
	for i in range(9):
		draw_rect(Rect2(i * 90, top_pad, 44, 900), Color(1, 1, 1, 0.035))
	for i in range(26):
		var sx := fmod(float(i * 173 + 41), 700.0) + 10.0
		var sy := top_pad + 24.0 + fmod(float(i * 97 + 13), 300.0)
		var tw := 0.35 + 0.65 * absf(sin(time * 1.6 + i * 2.1))
		star(Vector2(sx, sy), 6.0, Color(1.0, 0.95, 0.75, 0.55 * tw))
	# arched moon window
	rr(Rect2(272, top_pad + 18, 176, 230), Color(0.10, 0.16, 0.42), 80)
	rr_outline(Rect2(272, top_pad + 18, 176, 230), Color(0.85, 0.68, 0.35), 80, 6)
	circ(Vector2(402, top_pad + 92), 34, Color(0.98, 0.95, 0.80))
	circ(Vector2(386, top_pad + 82), 30, Color(0.10, 0.16, 0.42))
	draw_line(Vector2(360, top_pad + 24), Vector2(360, top_pad + 244), Color(0.85, 0.68, 0.35), 5.0, true)
	# wall lamps
	for lx in [84.0, 636.0]:
		circ(Vector2(lx, top_pad + 120), 52, Color(1.0, 0.80, 0.40, 0.18))
		draw_colored_polygon(PackedVector2Array([Vector2(lx - 34, top_pad + 138),
			Vector2(lx + 34, top_pad + 138), Vector2(lx + 18, top_pad + 92),
			Vector2(lx - 18, top_pad + 92)]), Color(1.0, 0.72, 0.35))
		draw_line(Vector2(lx, top_pad + 138), Vector2(lx, top_pad + 190), Color(0.85, 0.68, 0.35), 7.0, true)
	# title plate
	txt("NIGHT %d  -  SERVED %d/%d" % [night, served_count, ghosts.size()], 360, top_pad + 292, 32,
		Color(0.85, 0.92, 1.0), 640)
	# strikes as little moons
	for i in range(3):
		var p := Vector2(306 + i * 54, top_pad + 330)
		circ(p, 17, Color(0.95, 0.35, 0.40) if i < strikes else Color(1, 1, 1, 0.22))
		if i < strikes:
			draw_line(p + Vector2(-9, -9), p + Vector2(9, 9), Color.WHITE, 5.0, true)
			draw_line(p + Vector2(9, -9), p + Vector2(-9, 9), Color.WHITE, 5.0, true)
	var shake := Vector2.ZERO
	if shake_t > 0.0:
		shake = Vector2(sin(time * 52.0) * 8.0 * shake_t, 0)
	if phase == "memorize":
		var n := ghosts.size()
		for i in range(n):
			var x := 360.0 + (float(i) - float(n - 1) * 0.5) * (560.0 / float(maxi(n, 1)))
			var s := 0.92 if n <= 3 else 0.78
			_draw_ghost(Vector2(x, 660) + shake, s, i, false)
			var g: Dictionary = ghosts[i]
			# speech bubble with room + tag colour
			var bw := 150.0
			rr(Rect2(x - bw * 0.5, 470, bw, 86), Color(1, 1, 1, 0.96), 20)
			draw_colored_polygon(PackedVector2Array([Vector2(x - 14, 554), Vector2(x + 14, 554),
				Vector2(x, 580)]), Color(1, 1, 1, 0.96))
			rr(Rect2(x - 62, 482, 124, 34), tag_color(int(g.tag)), 10)
			txt("ROOM %d" % int(g.room), x, 508, 27, Color(0.14, 0.12, 0.28), 130)
			txt(str(g.name), x, 544, 25, Color(0.30, 0.26, 0.50), 140)
		# countdown bar
		var frac := clampf(phase_t / _memorize_time(), 0.0, 1.0)
		rr(Rect2(110, 812, 500, 30), Color(1, 1, 1, 0.20), 15)
		if frac > 0.02:
			rr(Rect2(114, 816, 492.0 * frac, 22),
				Color(0.45, 0.90, 0.60) if frac > 0.35 else Color(0.98, 0.55, 0.35), 11)
		txt("MEMORIZE!  (tap to start early)", 360, 792, 32, Color(1.0, 0.88, 0.55), 640)
	elif phase == "serve":
		# waiting queue behind, front ghost big in the middle
		for qi in range(queue.size() - 1, 0, -1):
			var gi := int(queue[qi])
			var x := 360.0 + float(qi) * 128.0
			if x < 660.0:
				_draw_ghost(Vector2(x, 620), 0.62, gi, false)
				var gq: Dictionary = ghosts[gi]
				txt(str(gq.name), x, 742, 24, Color(0.80, 0.88, 1.0, 0.85), 130)
		var gi0 := front_ghost()
		if gi0 >= 0:
			_draw_ghost(Vector2(330, 620) + shake, 1.25, gi0, happy_t > 0.0)
			var g0: Dictionary = ghosts[gi0]
			rr(Rect2(170, 428, 320, 62), Color(1, 1, 1, 0.96), 18)
			txt("%s wants their key!" % g0.name, 330, 470, 32, Color(0.20, 0.16, 0.42), 310)
		txt("Tap the correct key below", 360, 842, 30, Color(0.85, 0.92, 1.0), 640)
	else:  # done
		for i in range(ghosts.size()):
			var x := 360.0 + (float(i) - float(ghosts.size() - 1) * 0.5) * 130.0
			_draw_ghost(Vector2(x, 630), 0.85, i, true)
		txt("ALL GUESTS TUCKED IN!", 360, 470, 44, Color(0.55, 0.98, 0.70), 660)
	# front desk
	rr(Rect2(40, 868, 640, 66), Color(0.42, 0.26, 0.16), 14)
	rr(Rect2(64, 922, 592, 84), Color(0.32, 0.19, 0.12), 10)
	for i in range(5):
		rr(Rect2(92 + i * 118, 938, 88, 52), Color(0.38, 0.23, 0.14), 8)
	# desk bell + candle
	circ(Vector2(120, 862), 26, Color(1.0, 0.82, 0.35))
	rr(Rect2(88, 862, 64, 10), Color(0.80, 0.62, 0.25), 5)
	circ(Vector2(604, 842), 30, Color(1.0, 0.75, 0.35, 0.25))
	draw_colored_polygon(PackedVector2Array([Vector2(604, 812), Vector2(616, 842),
		Vector2(592, 842)]), Color(1.0, 0.72, 0.30))
	rr(Rect2(594, 842, 20, 28), Color(0.98, 0.95, 0.88), 4)
	# message pill
	if msg_t > 0.0 and msg != "":
		rr(Rect2(50, 948, 620, 50), Color(0.10, 0.08, 0.28, 0.92), 18)
		txt(msg, 360, 982, 27, Color.WHITE, 610)
	# key rack
	rr(Rect2(24, 1006, 672, 228), Color(0.20, 0.14, 0.10, 0.85), 22)
	txt("KEY RACK", 360, 1036, 24, Color(1.0, 0.85, 0.55, 0.9), 300)
	for i in range(keys.size()):
		_draw_key(i)
	# sparkles
	for sp in sparkles:
		var d: Dictionary = sp
		var a: float = 1.0 - float(d.t) / 0.8
		var p: Vector2 = d.pos
		star(p + Vector2(0, -float(d.t) * 40.0), 14.0 * a + 4.0, Color(1.0, 0.90, 0.45, a))

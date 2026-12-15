extends "res://scripts/game_base.gd"
## Flag Quiz Voyage — portrait 720x1280. A flag flies from the mast;
## name its country to sail to the next port. Twelve correct answers
## complete the voyage. Flags are drawn from simple stripe, cross,
## circle and diamond patterns. 3 hearts, 210 seconds.

const GOAL: int = 12
const TIME_LIMIT: float = 210.0
const COUNTRIES: Array = ["Japan", "Germany", "France", "Italy", "Sweden",
	"Canada", "Brazil", "Spain", "Netherlands", "Greece", "Switzerland",
	"Jamaica"]

var hearts: int = 3
var correct: int = 0
var streak: int = 0
var time_left: float = TIME_LIMIT
var state: String = "play"  # play | feedback | over
var state_t: float = 0.0
var order: Array = []
var order_pos: int = 0
var current: int = 0  # index into COUNTRIES
var choices: Array = []  # country indices
var correct_idx: int = 0
var picked_idx: int = -1
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
	return {"title": "Flag Quiz Voyage",
		"tagline": "Name the flag, sail the seas!",
		"howto": ["A flag flies from the ship's mast.",
			"Tap the name of the country it belongs to.",
			"Each right answer sails you to the next port.",
			"Reach port 12 before hearts or time run out!"],
		"bg": Color(0.07, 0.20, 0.38), "accent": Color(0.99, 0.80, 0.35),
		"accent2": Color(0.45, 0.85, 0.95)}

func start_game() -> void:
	hearts = 3
	correct = 0
	streak = 0
	time_left = TIME_LIMIT
	state = "play"
	particles = []
	order = []
	for i in range(COUNTRIES.size()):
		order.append(i)
	_shuffle(order)
	order_pos = 0
	msg = "Cast off! Which flag is this?"
	msg_t = 3.0
	_new_question()
	_update_hud()

func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: int = int(arr[i])
		arr[i] = arr[j]
		arr[j] = tmp

func _new_question() -> void:
	if order_pos >= order.size():
		var last: int = current
		_shuffle(order)
		if int(order[0]) == last:
			var tmp: int = int(order[0])
			order[0] = order[1]
			order[1] = tmp
		order_pos = 0
	current = int(order[order_pos])
	order_pos += 1
	choices = [current]
	while choices.size() < 4:
		var cand: int = rng.randi_range(0, COUNTRIES.size() - 1)
		if not choices.has(cand):
			choices.append(cand)
	_shuffle(choices)
	correct_idx = choices.find(current)
	picked_idx = -1
	state = "play"

func country_name() -> String:
	return String(COUNTRIES[current])

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("PORT %d/%d   HEARTS %d   %ds" % [correct, GOAL, hearts,
		int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
	if ctx != null:
		ctx.sfx(n, pitch)

func _add(n: int) -> void:
	if ctx != null:
		ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-240, 240),
			rng.randf_range(-320, -40)), "t": 0.0, "col": col})

func _choice_rect(i: int) -> Rect2:
	var col: int = i % 2
	var row: int = i / 2
	return Rect2(56.0 + float(col) * 324.0, 612.0 + float(row) * 150.0, 284.0, 122.0)

func answer(i: int) -> bool:
	if state != "play" or i < 0 or i >= choices.size():
		return false
	picked_idx = i
	state = "feedback"
	state_t = 1.1
	if i == correct_idx:
		correct += 1
		streak += 1
		var pts: int = 70 + mini(streak, 10) * 5
		_add(pts)
		_sfx("coin", 0.95 + float(mini(streak, 8)) * 0.05)
		_burst(Vector2(W * 0.5, 400.0), Color(0.99, 0.85, 0.45), 26)
		msg = "Yes, %s! Sailing to port %d. +%d" % [country_name(), correct, pts]
		msg_t = 2.4
		_update_hud()
		return true
	hearts -= 1
	streak = 0
	_sfx("hurt")
	_burst(Vector2(W * 0.5, 400.0), Color(0.92, 0.42, 0.36), 16)
	msg = "Rough seas! That was %s." % country_name()
	msg_t = 2.6
	_update_hud()
	return false

func _after_feedback() -> void:
	if correct >= GOAL:
		state = "over"
		_sfx("win")
		if ctx != null:
			ctx.end_game(true, "VOYAGE COMPLETE, CAPTAIN!")
		return
	if hearts <= 0:
		state = "over"
		_sfx("lose")
		if ctx != null:
			ctx.end_game(false, "SHIPWRECKED AT PORT %d" % correct)
		return
	_new_question()
	_update_hud()

func process_game(delta: float) -> void:
	time += delta
	if msg_t > 0.0:
		msg_t -= delta
	if state == "feedback":
		state_t -= delta
		if state_t <= 0.0:
			_after_feedback()
	elif state == "play":
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			state = "over"
			_sfx("lose")
			_update_hud()
			if ctx != null:
				ctx.end_game(false, "BECALMED - %d PORTS" % correct)
			return
		_update_hud()
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 620.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 1.05:
			kept.append(d)
	particles = kept

func handle_input(event: InputEvent) -> void:
	if not is_press(event):
		return
	var p: Vector2 = press_pos(event)
	for i in range(choices.size()):
		if _choice_rect(i).has_point(p):
			answer(i)
			return
	_sfx("ui", 0.7)

func smoke_exercise() -> Dictionary:
	var before: int = correct
	var tapped: bool = answer(correct_idx)
	return {"ok": tapped and correct == before + 1,
		"correct": correct, "flag": country_name()}

# ---------- flag drawing ----------
func _hstripes(r: Rect2, cols: Array) -> void:
	var n: int = cols.size()
	for i in range(n):
		var col: Color = cols[i]
		draw_rect(Rect2(r.position.x, r.position.y + r.size.y * float(i) / float(n),
			r.size.x, r.size.y / float(n) + 1.0), col)

func _vstripes(r: Rect2, cols: Array) -> void:
	var n: int = cols.size()
	for i in range(n):
		var col: Color = cols[i]
		draw_rect(Rect2(r.position.x + r.size.x * float(i) / float(n), r.position.y,
			r.size.x / float(n) + 1.0, r.size.y), col)

func _draw_flag(idx: int, r: Rect2) -> void:
	var cx: float = r.position.x + r.size.x * 0.5
	var cy: float = r.position.y + r.size.y * 0.5
	match idx:
		0:  # Japan
			draw_rect(r, Color.WHITE)
			circ(Vector2(cx, cy), r.size.y * 0.30, Color(0.80, 0.10, 0.20))
		1:  # Germany
			_hstripes(r, [Color(0.08, 0.08, 0.08), Color(0.85, 0.12, 0.16),
				Color(0.98, 0.80, 0.15)])
		2:  # France
			_vstripes(r, [Color(0.10, 0.25, 0.62), Color.WHITE,
				Color(0.88, 0.16, 0.24)])
		3:  # Italy
			_vstripes(r, [Color(0.10, 0.55, 0.32), Color.WHITE,
				Color(0.85, 0.18, 0.24)])
		4:  # Sweden
			draw_rect(r, Color(0.08, 0.35, 0.66))
			draw_rect(Rect2(r.position.x + r.size.x * 0.30, r.position.y,
				r.size.x * 0.14, r.size.y), Color(0.98, 0.80, 0.15))
			draw_rect(Rect2(r.position.x, cy - r.size.y * 0.09, r.size.x,
				r.size.y * 0.18), Color(0.98, 0.80, 0.15))
		5:  # Canada
			_vstripes(r, [Color(0.85, 0.12, 0.18), Color.WHITE,
				Color(0.85, 0.12, 0.18)])
			star(Vector2(cx, cy - 8.0), r.size.y * 0.24, Color(0.85, 0.12, 0.18), 0.0)
			draw_rect(Rect2(cx - 5, cy + r.size.y * 0.14, 10, r.size.y * 0.16),
				Color(0.85, 0.12, 0.18))
		6:  # Brazil
			draw_rect(r, Color(0.08, 0.55, 0.30))
			var dia := PackedVector2Array([
				Vector2(cx, r.position.y + 18), Vector2(r.position.x + r.size.x - 34, cy),
				Vector2(cx, r.position.y + r.size.y - 18),
				Vector2(r.position.x + 34, cy)])
			draw_colored_polygon(dia, Color(0.98, 0.85, 0.18))
			circ(Vector2(cx, cy), r.size.y * 0.21, Color(0.10, 0.22, 0.62))
			star(Vector2(cx, cy), r.size.y * 0.10, Color.WHITE, 0.3)
		7:  # Spain
			draw_rect(r, Color(0.98, 0.80, 0.15))
			draw_rect(Rect2(r.position.x, r.position.y, r.size.x, r.size.y * 0.25),
				Color(0.85, 0.12, 0.18))
			draw_rect(Rect2(r.position.x, r.position.y + r.size.y * 0.75, r.size.x,
				r.size.y * 0.25), Color(0.85, 0.12, 0.18))
		8:  # Netherlands
			_hstripes(r, [Color(0.78, 0.14, 0.22), Color.WHITE,
				Color(0.12, 0.30, 0.62)])
		9:  # Greece
			_hstripes(r, [Color(0.12, 0.38, 0.72), Color.WHITE, Color(0.12, 0.38, 0.72),
				Color.WHITE, Color(0.12, 0.38, 0.72), Color.WHITE,
				Color(0.12, 0.38, 0.72), Color.WHITE, Color(0.12, 0.38, 0.72)])
			var canton := Rect2(r.position.x, r.position.y, r.size.x * 0.36,
				r.size.y * 5.0 / 9.0)
			draw_rect(canton, Color(0.12, 0.38, 0.72))
			draw_rect(Rect2(canton.position.x + canton.size.x * 0.40, canton.position.y,
				canton.size.x * 0.20, canton.size.y), Color.WHITE)
			draw_rect(Rect2(canton.position.x,
				canton.position.y + canton.size.y * 0.40, canton.size.x,
				canton.size.y * 0.20), Color.WHITE)
		10:  # Switzerland
			draw_rect(r, Color(0.85, 0.12, 0.18))
			draw_rect(Rect2(cx - r.size.y * 0.09, cy - r.size.y * 0.30,
				r.size.y * 0.18, r.size.y * 0.60), Color.WHITE)
			draw_rect(Rect2(cx - r.size.y * 0.30, cy - r.size.y * 0.09,
				r.size.y * 0.60, r.size.y * 0.18), Color.WHITE)
		11:  # Jamaica
			draw_rect(r, Color(0.08, 0.52, 0.28))
			var left := PackedVector2Array([r.position,
				Vector2(r.position.x, r.position.y + r.size.y), Vector2(cx, cy)])
			var right := PackedVector2Array([
				Vector2(r.position.x + r.size.x, r.position.y),
				Vector2(r.position.x + r.size.x, r.position.y + r.size.y),
				Vector2(cx, cy)])
			draw_colored_polygon(left, Color(0.08, 0.08, 0.08))
			draw_colored_polygon(right, Color(0.08, 0.08, 0.08))
			draw_line(r.position, r.position + r.size, Color(0.98, 0.82, 0.15), 26.0)
			draw_line(Vector2(r.position.x + r.size.x, r.position.y),
				Vector2(r.position.x, r.position.y + r.size.y),
				Color(0.98, 0.82, 0.15), 26.0)
	rr_outline(r, Color(0.10, 0.16, 0.28), 6, 4)

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.35, 0.62, 0.88), Color(0.10, 0.32, 0.58))
	# sun, clouds, gulls
	circ(Vector2(618, top_pad + 66), 52, Color(1.0, 0.90, 0.55, 0.35))
	circ(Vector2(618, top_pad + 66), 34, Color(1.0, 0.90, 0.55))
	for i in range(3):
		var clx: float = fmod(90.0 + float(i) * 260.0 + time * 14.0, W + 180.0) - 90.0
		var cly: float = top_pad + 52.0 + float(i) * 34.0
		circ(Vector2(clx, cly), 30, Color(1, 1, 1, 0.85))
		circ(Vector2(clx + 34, cly + 6), 24, Color(1, 1, 1, 0.85))
		circ(Vector2(clx - 34, cly + 8), 22, Color(1, 1, 1, 0.85))
	for i in range(3):
		var gx: float = 130.0 + float(i) * 90.0 + sin(time * 1.4 + float(i)) * 16.0
		var gy: float = top_pad + 120.0 + float(i) * 26.0
		var flap: float = sin(time * 6.0 + float(i) * 2.0) * 7.0
		draw_line(Vector2(gx - 20, gy + flap), Vector2(gx, gy), Color(0.15, 0.25, 0.40), 4.0)
		draw_line(Vector2(gx, gy), Vector2(gx + 20, gy + flap), Color(0.15, 0.25, 0.40), 4.0)
	# progress, hearts, timer
	rr(Rect2(56, top_pad + 12, W - 112, 20), Color(0, 0, 0, 0.40), 10)
	rr(Rect2(56, top_pad + 12, (W - 112.0) * float(correct) / float(GOAL), 20),
		Color(0.99, 0.80, 0.35), 10)
	for i in range(3):
		var hx: float = 70.0 + float(i) * 50.0
		var hcol: Color = Color(0.92, 0.36, 0.42) if i < hearts else Color(1, 1, 1, 0.30)
		circ(Vector2(hx - 10, top_pad + 58), 13, hcol)
		circ(Vector2(hx + 10, top_pad + 58), 13, hcol)
		var tri := PackedVector2Array([Vector2(hx - 21, top_pad + 66),
			Vector2(hx + 21, top_pad + 66), Vector2(hx, top_pad + 94)])
		draw_colored_polygon(tri, hcol)
	var tfrac: float = clampf(time_left / TIME_LIMIT, 0.0, 1.0)
	rr(Rect2(240, top_pad + 48, 300, 18), Color(0, 0, 0, 0.40), 9)
	rr(Rect2(240, top_pad + 48, 300.0 * tfrac, 18),
		Color(0.55, 0.95, 0.65) if time_left > 30.0 else Color(0.95, 0.42, 0.38), 9)
	if streak >= 3:
		txt("STREAK x%d" % streak, 120, top_pad + 122, 25, Color(0.99, 0.85, 0.45), 210)
	# mast + flag with a gentle wave shadow
	var flag_r := Rect2(140.0, top_pad + 150.0, 452.0, 286.0)
	rr(Rect2(112, top_pad + 128, 16, 360), Color(0.38, 0.25, 0.14), 7)
	circ(Vector2(120, top_pad + 124), 14, Color(0.99, 0.80, 0.35))
	rr(Rect2(flag_r.position.x + 8, flag_r.position.y + 12, flag_r.size.x, flag_r.size.y),
		Color(0, 0, 0, 0.25), 8)
	_draw_flag(current, flag_r)
	txt("Which country flies this flag?", W * 0.5, 592, 29,
		Color(1, 1, 1, 0.97), 640)
	# answer buttons
	for i in range(choices.size()):
		var r: Rect2 = _choice_rect(i)
		var body: Color = Color(0.10, 0.26, 0.46, 0.96)
		if state == "feedback" and i == correct_idx:
			body = Color(0.22, 0.58, 0.34)
		elif state == "feedback" and i == picked_idx:
			body = Color(0.78, 0.30, 0.28)
		rr(Rect2(r.position.x, r.position.y + 7, r.size.x, r.size.y),
			Color(0, 0, 0, 0.30), 18)
		rr(r, body, 18)
		rr_outline(r, Color(0.99, 0.80, 0.35) if i == picked_idx else Color(0.65, 0.85, 0.98),
			18, 4)
		txt(String(COUNTRIES[int(choices[i])]), r.position.x + r.size.x * 0.5,
			r.position.y + 78, 40, Color.WHITE, r.size.x - 24.0)
	# sea, ports route and the ship
	var sea_y: float = 946.0
	rr(Rect2(0, sea_y, W, 190), Color(0.08, 0.38, 0.62), 0)
	for i in range(10):
		var wx: float = fmod(float(i) * 96.0 + time * 46.0, W + 96.0) - 48.0
		var wy: float = sea_y + 118.0 + float((i * 37) % 52)
		draw_arc(Vector2(wx, wy), 26, PI * 1.08, PI * 1.92, 20,
			Color(1, 1, 1, 0.45), 4.0, true)
	var route_y: float = sea_y + 74.0
	for i in range(GOAL + 1):
		var px: float = 52.0 + (W - 104.0) * float(i) / float(GOAL)
		if i > 0:
			var qx: float = 52.0 + (W - 104.0) * float(i - 1) / float(GOAL)
			draw_line(Vector2(qx, route_y), Vector2(px, route_y),
				Color(1, 1, 1, 0.55), 3.0)
		circ(Vector2(px, route_y), 11 if i == GOAL else 8,
			Color(0.99, 0.80, 0.35) if i <= correct else Color(1, 1, 1, 0.45))
	var ship_x: float = 52.0 + (W - 104.0) * float(correct) / float(GOAL)
	var ship_y: float = route_y - 26.0 + sin(time * 2.4) * 5.0
	var hull := PackedVector2Array([Vector2(ship_x - 34, ship_y),
		Vector2(ship_x + 34, ship_y), Vector2(ship_x + 22, ship_y + 20),
		Vector2(ship_x - 22, ship_y + 20)])
	draw_colored_polygon(hull, Color(0.48, 0.30, 0.16))
	draw_line(Vector2(ship_x, ship_y), Vector2(ship_x, ship_y - 46),
		Color(0.38, 0.25, 0.14), 5.0)
	var sail := PackedVector2Array([Vector2(ship_x + 3, ship_y - 46),
		Vector2(ship_x + 3, ship_y - 6), Vector2(ship_x + 30, ship_y - 6)])
	draw_colored_polygon(sail, Color.WHITE)
	txt("PORT %d OF %d" % [correct, GOAL], W * 0.5, sea_y + 40, 25,
		Color(1, 1, 1, 0.95), 400)
	for p in particles:
		var pd: Dictionary = p
		var pos2: Vector2 = pd["pos"]
		var col: Color = pd["col"]
		var a: float = 1.0 - float(pd["t"]) / 1.05
		circ(pos2, 6.0 * a + 2.0, Color(col.r, col.g, col.b, a))
	var pill := Rect2(50, H - 104, W - 100, 56)
	rr(pill, Color(0.06, 0.16, 0.32, 0.95), 14)
	var line: String = msg if msg_t > 0.0 and msg != "" else "Stripes, crosses and circles - name that flag!"
	txt(line, W * 0.5, H - 68, 25, Color.WHITE, W - 130.0)

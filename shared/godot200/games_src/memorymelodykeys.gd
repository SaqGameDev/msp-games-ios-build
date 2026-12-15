extends "res://scripts/game_base.gd"
## Memory Melody Keys — listen to a piano melody, then play it back from memory.

const KEYS: int = 8
const KEY_NAMES: Array = ["C", "D", "E", "F", "G", "A", "B", "C"]
const KEY_COLORS: Array = [
	Color(0.98, 0.42, 0.42), Color(0.99, 0.62, 0.30), Color(0.99, 0.82, 0.30),
	Color(0.55, 0.88, 0.45), Color(0.30, 0.85, 0.75), Color(0.35, 0.65, 0.98),
	Color(0.62, 0.50, 0.98), Color(0.95, 0.50, 0.85)]
const KEY_PITCH: Array = [0.72, 0.81, 0.91, 0.96, 1.08, 1.21, 1.36, 1.44]
const MAX_ROUND: int = 5

var round_n: int = 1
var lives: int = 3
var melody: Array = []
var phase: String = "listen"
var play_idx: int = -1
var play_timer: float = 0.0
var input_idx: int = 0
var input_time: float = 30.0
var input_max: float = 30.0
var between_timer: float = 0.0
var next_action: String = ""
var message: String = ""
var msg_timer: float = 0.0
var flash: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var wrong_flash: float = 0.0
var particles: Array = []
var over: bool = false
var hud_sec: int = -1

func meta() -> Dictionary:
	return {"title": "Memory Melody Keys", "tagline": "Hear it. Remember it. Play it.",
		"howto": ["Watch and listen as the piano plays a melody.",
			"Then tap the same keys in the same order.",
			"Each round adds a note. Wrong notes cost a heart.",
			"Finish all 5 melodies to win the recital!"],
		"bg": Color(0.10, 0.08, 0.24), "accent": Color(0.99, 0.82, 0.30),
		"accent2": Color(0.95, 0.50, 0.85)}

func start_game() -> void:
	round_n = 1
	lives = 3
	over = false
	particles.clear()
	_new_melody()
	_begin_listen("Round 1 — listen closely!")

func _new_melody() -> void:
	melody.clear()
	var length: int = 2 + round_n
	var last: int = -1
	for i in range(length):
		var note: int = rng.randi_range(0, KEYS - 1)
		if note == last:
			note = (note + rng.randi_range(1, 3)) % KEYS
		melody.append(note)
		last = note
	input_idx = 0

func _begin_listen(msg: String) -> void:
	phase = "listen"
	play_idx = -1
	play_timer = 0.65
	input_idx = 0
	message = msg
	msg_timer = 2.2
	_update_hud(true)

func _begin_input() -> void:
	phase = "input"
	play_idx = -1
	input_idx = 0
	input_max = 14.0 + float(melody.size()) * 4.0
	input_time = input_max
	message = "Your turn — play it back!"
	msg_timer = 2.0
	ctx.sfx("ui", 1.2)
	_update_hud(true)

func _update_hud(force: bool = false) -> void:
	var sec: int = int(ceil(input_time)) if phase == "input" else -1
	if force or sec != hud_sec:
		hud_sec = sec
		if phase == "input":
			ctx.set_hud("ROUND %d/%d   %ds" % [round_n, MAX_ROUND, sec])
		else:
			ctx.set_hud("ROUND %d/%d" % [round_n, MAX_ROUND])

func process_game(delta: float) -> void:
	super.process_game(delta)
	if over:
		return
	msg_timer = maxf(0.0, msg_timer - delta)
	wrong_flash = maxf(0.0, wrong_flash - delta * 2.0)
	for i in range(KEYS):
		flash[i] = maxf(0.0, float(flash[i]) - delta * 2.4)
	_update_particles(delta)
	if phase == "listen":
		play_timer -= delta
		if play_timer <= 0.0:
			play_idx += 1
			if play_idx >= melody.size():
				_begin_input()
			else:
				var note: int = int(melody[play_idx])
				flash[note] = 1.0
				ctx.sfx("pop", float(KEY_PITCH[note]))
				_spawn_notes(note)
				play_timer = maxf(0.42, 0.68 - float(round_n) * 0.045)
	elif phase == "input":
		input_time -= delta
		_update_hud()
		if input_time <= 0.0:
			_lose_life("Time ran out!")
	elif phase == "between":
		between_timer -= delta
		if between_timer <= 0.0:
			if next_action == "next_round":
				_new_melody()
				_begin_listen("Round %d — listen closely!" % round_n)
			else:
				_begin_listen("Listen again, then retry.")
	queue_redraw()

func press_key(k: int) -> bool:
	if over or k < 0 or k >= KEYS:
		return false
	flash[k] = 1.0
	ctx.sfx("pop", float(KEY_PITCH[k]))
	_spawn_notes(k)
	if phase != "input":
		return false
	var expected: int = int(melody[input_idx])
	if k != expected:
		wrong_flash = 1.0
		ctx.sfx("bad", 0.8)
		_lose_life("Wrong note!")
		return false
	input_idx += 1
	ctx.add_score(25 + round_n * 5)
	ctx.sfx("good", float(KEY_PITCH[k]))
	if input_idx >= melody.size():
		_round_complete()
	return true

func _round_complete() -> void:
	var bonus: int = 100 + round_n * 50 + int(input_time) * 2
	ctx.add_score(bonus)
	_burst(Vector2(W * 0.5, H * 0.34))
	if round_n >= MAX_ROUND:
		over = true
		ctx.sfx("win", 1.0)
		ctx.end_game(true, "RECITAL STAR!")
		return
	round_n += 1
	phase = "between"
	next_action = "next_round"
	between_timer = 1.5
	message = "Beautiful! +%d bonus" % bonus
	msg_timer = 1.6
	ctx.sfx("coin", 1.15)
	_update_hud(true)

func _lose_life(reason: String) -> void:
	lives -= 1
	if lives <= 0:
		over = true
		ctx.sfx("lose", 0.9)
		ctx.end_game(false, "THE MUSIC FADES...")
		return
	phase = "between"
	next_action = "retry"
	between_timer = 1.4
	message = reason + "  %d hearts left." % lives
	msg_timer = 1.8
	_update_hud(true)

func handle_input(event: InputEvent) -> void:
	if over or not is_press(event):
		return
	var p: Vector2 = press_pos(event)
	for i in range(KEYS):
		if key_rect(i).has_point(p):
			press_key(i)
			return

func key_rect(i: int) -> Rect2:
	var margin: float = W * 0.045
	var area_w: float = W - margin * 2.0
	var kw: float = area_w / float(KEYS)
	var top: float = H * 0.52
	return Rect2(margin + kw * float(i) + 3.0, top, kw - 6.0, H * 0.38)

func _spawn_notes(k: int) -> void:
	var r: Rect2 = key_rect(k)
	var col: Color = KEY_COLORS[k]
	for i in range(5):
		particles.append({"pos": Vector2(r.get_center().x + rng.randf_range(-14.0, 14.0), r.position.y + 30.0),
			"vel": Vector2(rng.randf_range(-35.0, 35.0), rng.randf_range(-150.0, -85.0)),
			"life": rng.randf_range(0.7, 1.2), "col": col, "r": rng.randf_range(5.0, 10.0)})

func _burst(center: Vector2) -> void:
	for i in range(42):
		var ang: float = rng.randf_range(0.0, TAU)
		var spd: float = rng.randf_range(70.0, 300.0)
		var col: Color = KEY_COLORS[rng.randi_range(0, KEYS - 1)]
		particles.append({"pos": center, "vel": Vector2(cos(ang), sin(ang)) * spd,
			"life": rng.randf_range(0.6, 1.3), "col": col, "r": rng.randf_range(4.0, 9.0)})

func _update_particles(delta: float) -> void:
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		var life: float = float(d["life"]) - delta
		if life <= 0.0:
			continue
		var pos: Vector2 = d["pos"]
		var vel: Vector2 = d["vel"]
		vel.y += 260.0 * delta
		d["pos"] = pos + vel * delta
		d["vel"] = vel
		d["life"] = life
		kept.append(d)
	particles = kept

func smoke_exercise() -> Dictionary:
	if melody.is_empty():
		_new_melody()
	if phase != "input":
		_begin_input()
	if round_n >= MAX_ROUND and input_idx >= melody.size() - 1:
		input_idx = 0
	var before: int = ctx.score
	var before_idx: int = input_idx
	var note: int = int(melody[input_idx])
	var ok: bool = press_key(note)
	var progressed: bool = input_idx > before_idx or phase == "between" or over
	return {"ok": ok and progressed and ctx.score > before, "round": round_n,
		"progress": input_idx, "score": ctx.score}

func _draw() -> void:
	grad_bg(Color(0.16, 0.11, 0.36), Color(0.05, 0.04, 0.16))
	# stage glow + curtains
	circ(Vector2(W * 0.5, H * 0.30), W * 0.46, Color(0.55, 0.40, 0.95, 0.14))
	for side in range(2):
		var x: float = 0.0 if side == 0 else W - W * 0.07
		rr(Rect2(x, top_pad, W * 0.07, H * 0.42), Color(0.55, 0.10, 0.22, 0.85), 8)
	# staff lines
	var staff_y: float = top_pad + 56.0
	for i in range(5):
		var y: float = staff_y + float(i) * 26.0
		draw_line(Vector2(W * 0.12, y), Vector2(W * 0.88, y), Color(1, 1, 1, 0.22), 2.0, true)
	# hearts
	for i in range(3):
		var hx: float = W * 0.5 + float(i - 1) * 52.0
		var col: Color = Color(0.98, 0.35, 0.45) if i < lives else Color(1, 1, 1, 0.18)
		circ(Vector2(hx - 9.0, top_pad + 30.0), 11.0, col)
		circ(Vector2(hx + 9.0, top_pad + 30.0), 11.0, col)
		draw_colored_polygon(PackedVector2Array([Vector2(hx - 19.0, top_pad + 34.0),
			Vector2(hx + 19.0, top_pad + 34.0), Vector2(hx, top_pad + 62.0)]), col)
	# melody progress dots on the staff
	var n: int = melody.size()
	if n > 0:
		for i in range(n):
			var x: float = W * 0.5 + (float(i) - float(n - 1) * 0.5) * 62.0
			var note: int = int(melody[i])
			var y: float = staff_y + 104.0 - float(note) * 13.0
			var col: Color = KEY_COLORS[note]
			var done: bool = (phase == "input" and i < input_idx) or phase == "between"
			var active: bool = phase == "listen" and i == play_idx
			if phase == "listen" and i > play_idx:
				col = Color(1, 1, 1, 0.20)
			elif done:
				col = Color(0.55, 0.95, 0.60)
			var r: float = 17.0 if active else 13.0
			circ(Vector2(x, y), r, col)
			circ(Vector2(x - 4.0, y - 4.0), r * 0.35, Color(1, 1, 1, 0.65))
			draw_line(Vector2(x + r - 2.0, y), Vector2(x + r - 2.0, y - 42.0), col, 4.0, true)
	# phase banner
	var banner: String = "LISTEN..." if phase == "listen" else ("YOUR TURN!" if phase == "input" else "...")
	txt(banner, W * 0.5, H * 0.425, 46, Color(0.99, 0.85, 0.40))
	if msg_timer > 0.0 and message != "":
		txt(message, W * 0.5, H * 0.465, 30, Color(1, 1, 1, 0.92))
	# input timer bar
	if phase == "input":
		var frac: float = clampf(input_time / maxf(input_max, 1.0), 0.0, 1.0)
		rr(Rect2(W * 0.14, H * 0.487, W * 0.72, 14.0), Color(0, 0, 0, 0.45), 7)
		var tcol: Color = Color(0.45, 0.90, 0.60) if frac > 0.3 else Color(0.98, 0.40, 0.35)
		rr(Rect2(W * 0.14, H * 0.487, W * 0.72 * frac, 14.0), tcol, 7)
	# piano body
	var body: Rect2 = Rect2(W * 0.025, H * 0.505, W * 0.95, H * 0.425)
	rr(Rect2(body.position + Vector2(0, 10), body.size), Color(0, 0, 0, 0.45), 26)
	rr(body, Color(0.13, 0.10, 0.22), 26)
	rr_outline(body, Color(0.99, 0.82, 0.30, 0.55), 26, 3)
	# keys
	for i in range(KEYS):
		var r: Rect2 = key_rect(i)
		var col: Color = KEY_COLORS[i]
		var f: float = float(flash[i])
		var press_off: float = f * 7.0
		var kr: Rect2 = Rect2(r.position + Vector2(0, press_off), r.size - Vector2(0, press_off))
		rr(Rect2(kr.position + Vector2(0, 6), kr.size), Color(0, 0, 0, 0.35), 14)
		rr(kr, Color(0.97, 0.96, 0.94).lerp(col, f * 0.75), 14)
		rr(Rect2(kr.position, Vector2(kr.size.x, kr.size.y * 0.30)), col.lerp(Color.WHITE, f * 0.35), 14)
		rr(Rect2(kr.position + Vector2(0, kr.size.y * 0.22), Vector2(kr.size.x, kr.size.y * 0.08)),
			col.lerp(Color.WHITE, f * 0.35), 4)
		if wrong_flash > 0.0 and phase == "between":
			rr(kr, Color(0.95, 0.25, 0.25, wrong_flash * 0.25), 14)
		txt(String(KEY_NAMES[i]), kr.get_center().x, kr.position.y + kr.size.y - 26.0, 38,
			Color(0.20, 0.16, 0.30))
		if f > 0.05:
			ring(Vector2(kr.get_center().x, kr.position.y + 44.0), 16.0 + (1.0 - f) * 26.0,
				Color(col, f * 0.8), 4.0)
	# decorative black keys
	for i in range(KEYS - 1):
		if i == 2 or i == 6:
			continue
		var left: Rect2 = key_rect(i)
		var bx: float = left.position.x + left.size.x + 3.0
		rr(Rect2(bx - 15.0, H * 0.52, 30.0, H * 0.20), Color(0.08, 0.07, 0.12), 8)
		rr(Rect2(bx - 15.0, H * 0.52, 30.0, 10.0), Color(1, 1, 1, 0.18), 5)
	# particles
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		circ(pos, float(d["r"]), Color(col, clampf(float(d["life"]), 0.0, 1.0)))
	txt("Round %d of %d" % [round_n, MAX_ROUND], W * 0.5, H * 0.972, 28, Color(1, 1, 1, 0.75))

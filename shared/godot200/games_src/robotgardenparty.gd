extends "res://scripts/game_base.gd"
## Robot Garden Party — portrait 720x1280. Queue movement + WATER commands,
## then press RUN and watch the robot water every flower in one run.
## 6 gardens, 3 attempts each, command limit per garden.

var level: int = 1
var attempts: int = 3
var phase: String = "plan"      # plan | run | done
var phase_t: float = 0.0
var queue: Array = []           # "U","D","L","R","W"
var step_idx: int = 0
var step_t: float = 0.0
var robot: Vector2i = Vector2i.ZERO
var robot_home: Vector2i = Vector2i.ZERO
var robot_draw: Vector2 = Vector2.ZERO
var facing: int = 1             # -1 left, 1 right
var flowers: Array = []         # Vector2i cells
var watered: Array = []         # Vector2i cells watered this run
var rocks: Array = []           # Vector2i cells
var bump_t: float = 0.0
var splash: Array = []          # {pos, vel, t}
var sparkles: Array = []        # {pos, t}
var msg: String = ""
var msg_t: float = 0.0

const COLS := 6
const ROWS := 7
const CELL := 86.0
const BOARD := Vector2(102, 178)
const LIMITS := [14, 20, 30, 34, 36, 38]

func meta() -> Dictionary:
	return {"title": "Robot Garden Party", "tagline": "Program the robot. Water every flower.",
		"howto": ["Tap arrows and WATER to build a command queue.",
			"Drive onto a flower, then use WATER on it.",
			"Tap RUN - the robot follows your program exactly.",
			"Water all flowers in one run. 6 gardens, 3 tries each."],
		"bg": Color(0.16, 0.48, 0.30), "accent": Color(0.45, 0.90, 0.55), "accent2": Color(1.0, 0.72, 0.40)}

func start_game() -> void:
	level = 1
	_load_level()

func _level_map(l: int) -> Array:
	match l:
		1:
			return ["......", "..R.F.", "......", ".R....", "....R.", "SF..F.", "......"]
		2:
			return ["....F.", ".RR...", "......", ".F..R.", "....F.", "SF....", "......"]
		3:
			return ["F....F", ".RR.R.", "......", "..F.R.", ".R....", "SF..F.", "......"]
		4:
			return ["..F...", ".RRR.F", "......", "F.RR..", "...R..", "SF..F.", "......"]
		5:
			return ["F...F.", ".R.R..", "..F.RF", ".R....", "..R.F.", "SF....", "......"]
		_:
			return [".F..F.", "R.R.R.", "..F...", ".R.RF.", "F.....", "SF..F.", "......"]

func _load_level() -> void:
	attempts = 3
	phase = "plan"
	phase_t = 0.0
	queue = []
	watered = []
	splash = []
	sparkles = []
	flowers = []
	rocks = []
	var map := _level_map(level)
	for y in range(ROWS):
		var row: String = map[y]
		for x in range(COLS):
			var ch := row.substr(x, 1)
			if ch == "F":
				flowers.append(Vector2i(x, y))
			elif ch == "R":
				rocks.append(Vector2i(x, y))
			elif ch == "S":
				robot_home = Vector2i(x, y)
	robot = robot_home
	robot_draw = cell_center(robot)
	facing = 1
	msg = "Garden %d: water %d flowers in %d commands!" % [level, flowers.size(), _limit()]
	msg_t = 3.2
	_update_hud()

func _limit() -> int:
	return LIMITS[level - 1]

func _update_hud() -> void:
	ctx.set_hud("GARDEN %d/6   TRIES %d" % [level, attempts])

func cell_center(c: Vector2i) -> Vector2:
	return BOARD + Vector2((float(c.x) + 0.5) * CELL, (float(c.y) + 0.5) * CELL)

func add_command(cmd: String) -> bool:
	if phase != "plan":
		return false
	if queue.size() >= _limit():
		msg = "Queue full! UNDO or RUN."
		msg_t = 1.8
		ctx.sfx("bad")
		return false
	queue.append(cmd)
	ctx.sfx("tap", 0.9 + float(queue.size() % 8) * 0.05)
	return true

func undo_command() -> void:
	if phase == "plan" and not queue.is_empty():
		queue.remove_at(queue.size() - 1)
		ctx.sfx("ui")

func clear_queue() -> void:
	if phase == "plan" and not queue.is_empty():
		queue = []
		ctx.sfx("ui")
		msg = "Queue cleared."
		msg_t = 1.4

func start_run() -> bool:
	if phase != "plan":
		return false
	if queue.is_empty():
		msg = "Queue some commands first!"
		msg_t = 1.8
		ctx.sfx("bad")
		return false
	phase = "run"
	step_idx = 0
	step_t = 0.38
	robot = robot_home
	watered = []
	ctx.sfx("power")
	msg = "Running program..."
	msg_t = 1.6
	return true

func _is_rock(c: Vector2i) -> bool:
	return rocks.has(c)

func execute_step() -> void:
	if phase != "run" or step_idx >= queue.size():
		return
	var cmd: String = queue[step_idx]
	step_idx += 1
	if cmd == "W":
		_do_water()
	else:
		var d := Vector2i.ZERO
		if cmd == "U":
			d = Vector2i(0, -1)
		elif cmd == "D":
			d = Vector2i(0, 1)
		elif cmd == "L":
			d = Vector2i(-1, 0)
			facing = -1
		elif cmd == "R":
			d = Vector2i(1, 0)
			facing = 1
		var target := robot + d
		if target.x < 0 or target.x >= COLS or target.y < 0 or target.y >= ROWS or _is_rock(target):
			bump_t = 0.35
			ctx.sfx("hit", 0.8)
			msg = "Bonk! Blocked."
			msg_t = 1.2
		else:
			robot = target
			ctx.sfx("tap", 1.2)
	if step_idx >= queue.size():
		_finish_run()

func _do_water() -> void:
	var p := cell_center(robot)
	for i in range(14):
		splash.append({"pos": p + Vector2(rng.randf_range(-26, 26), -34),
			"vel": Vector2(rng.randf_range(-70, 70), rng.randf_range(-40, 60)), "t": 0.0})
	ctx.sfx("pop", 0.8)
	if flowers.has(robot) and not watered.has(robot):
		watered.append(robot)
		ctx.add_score(150)
		ctx.sfx("good", 1.05)
		for i in range(6):
			sparkles.append({"pos": p + Vector2(rng.randf_range(-34, 34), rng.randf_range(-44, 6)), "t": 0.0})
		msg = "Watered! %d/%d flowers." % [watered.size(), flowers.size()]
		msg_t = 1.6
	elif flowers.has(robot):
		msg = "Already watered that one."
		msg_t = 1.2
	else:
		msg = "Watered the grass. Oops!"
		msg_t = 1.2

func _finish_run() -> void:
	if watered.size() >= flowers.size():
		var bonus := 200 + (_limit() - queue.size()) * 15
		ctx.add_score(bonus)
		ctx.sfx("win")
		phase = "done"
		phase_t = 1.9
		msg = "Garden %d blooming! Bonus +%d" % [level, bonus]
		msg_t = 1.9
		for f in flowers:
			var c: Vector2i = f
			for i in range(4):
				sparkles.append({"pos": cell_center(c) + Vector2(rng.randf_range(-30, 30),
					rng.randf_range(-40, 0)), "t": rng.randf_range(0.0, 0.3)})
		return
	attempts -= 1
	ctx.sfx("lose")
	_update_hud()
	if attempts <= 0:
		ctx.end_game(false, "THE FLOWERS WILTED!")
		return
	phase = "plan"
	queue = []
	watered = []
	robot = robot_home
	msg = "Not all watered - %d tries left. Reprogram!" % attempts
	msg_t = 2.6

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	if bump_t > 0.0:
		bump_t -= delta
	robot_draw = robot_draw.lerp(cell_center(robot), clampf(delta * 9.0, 0.0, 1.0))
	var kept_s: Array = []
	for sp in splash:
		var d: Dictionary = sp
		d["t"] = float(d.t) + delta
		var p: Vector2 = d.pos
		var v: Vector2 = d.vel
		v.y += 420.0 * delta
		d["vel"] = v
		d["pos"] = p + v * delta
		if float(d.t) < 0.65:
			kept_s.append(d)
	splash = kept_s
	var kept_k: Array = []
	for sp in sparkles:
		var d: Dictionary = sp
		d["t"] = float(d.t) + delta
		if float(d.t) < 0.85:
			kept_k.append(d)
	sparkles = kept_k
	if phase == "run":
		step_t -= delta
		if step_t <= 0.0:
			step_t = 0.42
			execute_step()
	elif phase == "done":
		phase_t -= delta
		if phase_t <= 0.0:
			level += 1
			if level > 6:
				ctx.end_game(true, "MASTER GARDEN PROGRAMMER!")
			else:
				_load_level()

# --- buttons ---
func cmd_rect(i: int) -> Rect2:
	# row 1: U D L R WATER
	return Rect2(28 + i * 136, 880, 124, 104)

func action_rect(i: int) -> Rect2:
	# row 2: UNDO CLEAR RUN(wide)
	if i == 2:
		return Rect2(364, 1000, 328, 104)
	return Rect2(28 + i * 168, 1000, 156, 104)

func handle_input(event: InputEvent) -> void:
	if not is_press(event):
		return
	var p := press_pos(event)
	var cmds := ["U", "D", "L", "R", "W"]
	for i in range(5):
		if cmd_rect(i).has_point(p):
			add_command(cmds[i])
			return
	if action_rect(0).has_point(p):
		undo_command()
	elif action_rect(1).has_point(p):
		clear_queue()
	elif action_rect(2).has_point(p):
		start_run()

func smoke_exercise() -> Dictionary:
	# program R, WATER (flower sits right of the start) and run it
	queue = []
	add_command("R")
	add_command("W")
	var before_score: int = ctx.score
	var home := robot
	if not start_run():
		return {"ok": false}
	execute_step()
	var moved: bool = robot != home
	execute_step()
	var ok: bool = moved and ctx.score > before_score
	return {"ok": ok, "level": level, "score": ctx.score, "attempts": attempts}

# --- drawing ---
func _draw_flower(c: Vector2i, idx: int) -> void:
	var p := cell_center(c)
	var is_wet := watered.has(c)
	var droop := 0.0 if is_wet else 10.0
	var sway := sin(time * 2.0 + float(idx) * 1.7) * (3.0 if is_wet else 1.0)
	var head := p + Vector2(sway, -18 + droop)
	# soil mound + stem + leaves
	draw_arc(p + Vector2(0, 30), 30.0, PI, TAU, 22, Color(0.42, 0.29, 0.17), 13.0, true)
	draw_line(p + Vector2(0, 30), head, Color(0.24, 0.62, 0.30), 7.0, true)
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, 16), p + Vector2(-24, 4),
		p + Vector2(-4, 28)]), Color(0.32, 0.72, 0.36))
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, 20), p + Vector2(24, 8),
		p + Vector2(4, 32)]), Color(0.28, 0.66, 0.32))
	var petal_cols := [Color(0.98, 0.50, 0.68), Color(0.72, 0.52, 0.98), Color(0.98, 0.62, 0.35),
		Color(0.45, 0.75, 0.98), Color(0.98, 0.85, 0.40), Color(0.95, 0.45, 0.45), Color(0.55, 0.92, 0.80)]
	var pc: Color = petal_cols[idx % petal_cols.size()]
	if not is_wet:
		pc = pc.lerp(Color(0.62, 0.60, 0.55), 0.55)
	for i in range(6):
		var a := TAU * float(i) / 6.0 + sin(time * 1.5 + idx) * 0.08
		circ(head + Vector2(cos(a), sin(a)) * 15.0, 12.0, pc)
	circ(head, 11.0, Color(1.0, 0.85, 0.35) if is_wet else Color(0.78, 0.70, 0.50))
	if is_wet:
		circ(head + Vector2(-4, -4), 3.5, Color(1, 1, 1, 0.9))
	else:
		# thirsty marker
		txt("?", head.x + 26, head.y - 16, 26, Color(1, 1, 1, 0.85), 30)

func _draw_robot() -> void:
	var p := robot_draw + Vector2(0, sin(time * 3.2) * 2.5)
	if bump_t > 0.0:
		p.x += sin(time * 55.0) * 5.0 * bump_t
	# shadow + treads
	draw_arc(p + Vector2(0, 38), 34.0, 0, PI, 22, Color(0, 0, 0, 0.22), 12.0, true)
	rr(Rect2(p + Vector2(-38, 20), Vector2(76, 24)), Color(0.25, 0.28, 0.36), 12)
	for i in range(3):
		circ(p + Vector2(-24 + i * 24, 32), 8, Color(0.55, 0.60, 0.70))
		circ(p + Vector2(-24 + i * 24, 32), 3.5, Color(0.25, 0.28, 0.36))
	# body
	rr(Rect2(p + Vector2(-36, -34), Vector2(72, 58)), Color(0.72, 0.80, 0.90), 16)
	rr(Rect2(p + Vector2(-36, -34), Vector2(72, 20)), Color(0.85, 0.90, 0.98), 10)
	# belly panel + heart light
	rr(Rect2(p + Vector2(-20, -4), Vector2(40, 22)), Color(0.16, 0.30, 0.42), 8)
	var pulse := 0.65 + 0.35 * sin(time * 4.5)
	circ(p + Vector2(0, 7), 7.0 * pulse + 2.0, Color(0.45, 0.98, 0.60))
	# head
	rr(Rect2(p + Vector2(-30, -78), Vector2(60, 46)), Color(0.80, 0.87, 0.96), 16)
	rr(Rect2(p + Vector2(-24, -72), Vector2(48, 34)), Color(0.12, 0.20, 0.34), 12)
	var blink := fmod(time, 3.4) < 0.12
	for ex in [-12.0, 12.0]:
		var eye := p + Vector2(ex + facing * 3.0, -55)
		if phase == "done":
			draw_arc(eye + Vector2(0, 4), 7.0, PI * 1.08, PI * 1.92, 14, Color(0.50, 0.98, 0.85), 3.5, true)
		elif blink:
			draw_line(eye + Vector2(-6, 0), eye + Vector2(6, 0), Color(0.50, 0.98, 0.85), 3.5, true)
		else:
			circ(eye, 6.5, Color(0.50, 0.98, 0.85))
			circ(eye + Vector2(-2, -2), 2.2, Color.WHITE)
	# antenna + party hat
	draw_line(p + Vector2(0, -78), p + Vector2(0, -98), Color(0.55, 0.62, 0.72), 5.0, true)
	circ(p + Vector2(0, -102), 7, Color(1.0, 0.55, 0.40))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-26, -76), p + Vector2(-6, -76),
		p + Vector2(-16, -112)]), Color(0.98, 0.62, 0.35))
	# arms, one holding a watering can
	draw_line(p + Vector2(-36, -18), p + Vector2(-56, 4 + sin(time * 3.0) * 4.0),
		Color(0.60, 0.68, 0.80), 13.0, true)
	draw_line(p + Vector2(36, -18), p + Vector2(58, 2), Color(0.60, 0.68, 0.80), 13.0, true)
	var can := p + Vector2(66, 12)
	rr(Rect2(can + Vector2(-17, -14), Vector2(34, 30)), Color(0.30, 0.72, 0.95), 8)
	draw_line(can + Vector2(14, -4), can + Vector2(34, -18), Color(0.30, 0.72, 0.95), 9.0, true)
	circ(can + Vector2(37, -20), 7, Color(0.22, 0.58, 0.85))
	draw_arc(can + Vector2(0, -14), 13.0, PI, TAU, 16, Color(0.22, 0.58, 0.85), 5.0, true)

func _cmd_label(cmd: String) -> String:
	match cmd:
		"U":
			return "UP"
		"D":
			return "DOWN"
		"L":
			return "LEFT"
		"R":
			return "RIGHT"
		_:
			return "WATER"

func _draw_arrow(c: Vector2, cmd: String, col: Color, s: float) -> void:
	var d := Vector2.ZERO
	if cmd == "U":
		d = Vector2(0, -1)
	elif cmd == "D":
		d = Vector2(0, 1)
	elif cmd == "L":
		d = Vector2(-1, 0)
	elif cmd == "R":
		d = Vector2(1, 0)
	else:
		# droplet
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -20) * s, c + Vector2(13, 6) * s,
			c + Vector2(-13, 6) * s]), col)
		circ(c + Vector2(0, 7) * s, 13.0 * s, col)
		circ(c + Vector2(-4, 3) * s, 4.0 * s, Color(1, 1, 1, 0.85))
		return
	var side := Vector2(-d.y, d.x)
	draw_line(c - d * 16.0 * s, c + d * 12.0 * s, col, 9.0 * s, true)
	draw_colored_polygon(PackedVector2Array([c + d * 24.0 * s,
		c + d * 4.0 * s + side * 13.0 * s, c + d * 4.0 * s - side * 13.0 * s]), col)

func _draw() -> void:
	grad_bg(Color(0.62, 0.90, 0.98), Color(0.45, 0.82, 0.62))
	# sun, clouds, party bunting
	circ(Vector2(648, 168), 34, Color(1.0, 0.90, 0.45))
	for i in range(4):
		var cx := fmod(float(i * 263 + 60) + time * 11.0, 860.0) - 70.0
		circ(Vector2(cx, 152 + fmod(float(i * 41), 26.0)), 24, Color(1, 1, 1, 0.9))
		circ(Vector2(cx + 30, 160 + fmod(float(i * 41), 26.0)), 18, Color(1, 1, 1, 0.9))
	var bunt_cols := [Color(0.98, 0.50, 0.55), Color(1.0, 0.82, 0.35), Color(0.45, 0.85, 0.95),
		Color(0.55, 0.92, 0.60), Color(0.85, 0.60, 0.98)]
	for i in range(12):
		var bx := 24.0 + i * 60.0
		var by := top_pad + 8.0 + sin(float(i) / 11.0 * PI) * 26.0
		draw_colored_polygon(PackedVector2Array([Vector2(bx, by), Vector2(bx + 44, by + 4),
			Vector2(bx + 22, by + 40)]), bunt_cols[i % bunt_cols.size()])
	rr(Rect2(96, 130, 528, 40), Color(1, 1, 1, 0.78), 16)
	txt("GARDEN %d/6    FLOWERS %d/%d    TRIES %d" % [level, watered.size(), flowers.size(), attempts],
		360, 159, 29, Color(0.10, 0.36, 0.22), 520)
	# board frame + checker grass
	rr(Rect2(BOARD - Vector2(12, 12), Vector2(COLS * CELL + 24, ROWS * CELL + 24)),
		Color(0.48, 0.33, 0.20), 20)
	for y in range(ROWS):
		for x in range(COLS):
			var r := Rect2(BOARD + Vector2(x * CELL, y * CELL), Vector2(CELL, CELL))
			draw_rect(r, Color(0.52, 0.84, 0.48) if (x + y) % 2 == 0 else Color(0.44, 0.78, 0.42))
	# home pad
	var home_p := cell_center(robot_home)
	rr(Rect2(home_p - Vector2(34, 34), Vector2(68, 68)), Color(0.98, 0.88, 0.55, 0.85), 14)
	txt("HOME", home_p.x, home_p.y + 40, 19, Color(0.45, 0.34, 0.14), 80)
	# rocks
	for rc in rocks:
		var c: Vector2i = rc
		var p := cell_center(c)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-36, 28), p + Vector2(-30, -12),
			p + Vector2(-4, -32), p + Vector2(28, -20), p + Vector2(38, 14), p + Vector2(28, 28)]),
			Color(0.52, 0.56, 0.64))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-30, -12), p + Vector2(-4, -32),
			p + Vector2(6, -4), p + Vector2(-16, 8)]), Color(0.66, 0.70, 0.78))
		circ(p + Vector2(16, 12), 5, Color(0.42, 0.46, 0.54))
	# flowers then robot
	for i in range(flowers.size()):
		var c: Vector2i = flowers[i]
		_draw_flower(c, i)
	_draw_robot()
	# splash + sparkles
	for sp in splash:
		var d: Dictionary = sp
		var p: Vector2 = d.pos
		circ(p, 5.0, Color(0.40, 0.80, 1.0, clampf(1.0 - float(d.t), 0.0, 1.0)))
	for sp in sparkles:
		var d: Dictionary = sp
		var p: Vector2 = d.pos
		var a: float = clampf(1.0 - float(d.t) / 0.85, 0.0, 1.0)
		star(p + Vector2(0, -float(d.t) * 34.0), 12.0 * a + 3.0, Color(1.0, 0.92, 0.45, a))
	# queue strip
	rr(Rect2(24, 792, 672, 76), Color(0.10, 0.30, 0.24, 0.88), 18)
	txt("QUEUE %d/%d" % [queue.size(), _limit()], 96, 822, 24, Color(0.75, 0.98, 0.85), 140)
	if queue.is_empty():
		txt("tap commands below...", 430, 838, 26, Color(1, 1, 1, 0.65), 420)
	for i in range(mini(queue.size(), 36)):
		var cx := 176.0 + float(i % 18) * 28.0
		var cy := 812.0 + float(i / 18) * 34.0
		var cmd: String = queue[i]
		var done_step := phase == "run" and i < step_idx
		var is_next := phase == "run" and i == step_idx
		var bg := Color(0.30, 0.75, 0.95) if cmd == "W" else Color(0.98, 0.80, 0.40)
		if done_step:
			bg = Color(0.45, 0.50, 0.48)
		rr(Rect2(cx - 13, cy - 13, 26, 26), bg, 7)
		if is_next:
			rr_outline(Rect2(cx - 15, cy - 15, 30, 30), Color.WHITE, 8, 3)
		_draw_arrow(Vector2(cx, cy), cmd, Color(0.14, 0.24, 0.30), 0.52)
	if queue.size() > 36:
		txt("+%d" % (queue.size() - 36), 676, 838, 24, Color.WHITE, 44)
	# command buttons
	var cmds := ["U", "D", "L", "R", "W"]
	for i in range(5):
		var r := cmd_rect(i)
		var is_water: bool = cmds[i] == "W"
		rr(r, Color(0.22, 0.68, 0.98) if is_water else Color(1, 1, 1, 0.94), 22)
		rr_outline(r, Color(0.16, 0.42, 0.28, 0.7), 22, 3)
		_draw_arrow(r.get_center() + Vector2(0, -16), cmds[i],
			Color.WHITE if is_water else Color(0.16, 0.42, 0.28), 1.15)
		txt(_cmd_label(cmds[i]), r.get_center().x, r.position.y + 88, 25,
			Color.WHITE if is_water else Color(0.16, 0.42, 0.28), 120)
	# action buttons
	var actions := ["UNDO", "CLEAR", "RUN!"]
	for i in range(3):
		var r := action_rect(i)
		var is_run := i == 2
		var col := Color(0.30, 0.85, 0.45) if is_run else Color(0.98, 0.88, 0.70)
		if phase != "plan":
			col = col.darkened(0.35)
		rr(r, col, 22)
		rr_outline(r, Color(0.16, 0.42, 0.28, 0.7), 22, 3)
		if is_run:
			draw_colored_polygon(PackedVector2Array([r.get_center() + Vector2(-86, -20),
				r.get_center() + Vector2(-86, 20), r.get_center() + Vector2(-52, 0)]), Color.WHITE)
		txt(actions[i], r.get_center().x + (22 if is_run else 0), r.get_center().y + 16, 40,
			Color.WHITE if is_run else Color(0.40, 0.30, 0.16), 300)
	# message pill
	if msg_t > 0.0 and msg != "":
		rr(Rect2(50, 1124, 620, 56), Color(0.10, 0.32, 0.24, 0.92), 18)
		txt(msg, 360, 1162, 27, Color.WHITE, 610)
	else:
		rr(Rect2(50, 1124, 620, 56), Color(1, 1, 1, 0.60), 18)
		txt("Drive onto a flower, then WATER it", 360, 1162, 27, Color(0.12, 0.38, 0.24), 610)
	if phase == "done":
		txt("ALL FLOWERS WATERED!", 360, 470, 48, Color(0.16, 0.62, 0.30), 680)

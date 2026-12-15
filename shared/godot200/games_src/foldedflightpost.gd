extends "res://scripts/game_base.gd"
## Folded Flight Post — landscape 1280x720. Drag back and release to flick
## a paper plane; ride the thermal columns and land it in the mailbox.
## Deliver 5 letters; each delivery gives you 3 planes.

var level: int = 1
var planes: int = 3
var phase: String = "aim"       # aim | flying | landed | done
var phase_t: float = 0.0
var plane_pos: Vector2 = Vector2(150, 420)
var plane_vel: Vector2 = Vector2.ZERO
var plane_rot: float = 0.0
var dragging: bool = false
var drag_pos: Vector2 = Vector2.ZERO
var wind: float = 0.0           # px/s^2 horizontal push
var thermals: Array = []        # x centres
var obstacles: Array = []       # {kind, rect} tree / chimney / house
var mailbox: Vector2 = Vector2(1120, 600)
var trail: Array = []           # {pos, t}
var puffs: Array = []           # {pos, vel, t, col}
var msg: String = ""
var msg_t: float = 0.0
var delivered: bool = false
var throw_no: int = 0

const START := Vector2(150, 420)
const GROUND_Y := 640.0
const GRAVITY := 330.0

func meta() -> Dictionary:
	return {"title": "Folded Flight Post", "tagline": "Flick it. Ride the thermals. Post it.",
		"howto": ["Drag back from the plane and release to flick it.",
			"Glowing thermal columns lift your plane upward.",
			"Watch the wind arrow - it changes every throw.",
			"Land in the mailbox. 5 deliveries, 3 planes each."],
		"bg": Color(0.45, 0.75, 0.98), "accent": Color(1.0, 0.55, 0.35), "accent2": Color(0.30, 0.85, 0.55)}

func start_game() -> void:
	level = 1
	_load_level()

func _load_level() -> void:
	planes = 3
	throw_no = 0
	var lrng := RandomNumberGenerator.new()
	lrng.seed = 9100 + level * 2711
	mailbox = Vector2(lrng.randf_range(1010, 1180), GROUND_Y)
	thermals = []
	var n_therm := 2 if level < 4 else 3
	for i in range(n_therm):
		var tx := 380.0 + float(i) * (520.0 / float(maxi(n_therm - 1, 1))) + lrng.randf_range(-60, 60)
		thermals.append(clampf(tx, 320.0, 940.0))
	obstacles = []
	# houses with chimneys and trees between start and mailbox
	var spots := [430.0, 640.0, 850.0]
	for i in range(2 + (1 if level >= 3 else 0)):
		var hx: float = spots[i] + lrng.randf_range(-40, 40)
		if absf(hx - mailbox.x) < 170.0:
			hx = mailbox.x - 220.0
		if i % 2 == 0:
			obstacles.append({"kind": "house", "rect": Rect2(hx - 62, GROUND_Y - 128, 124, 128)})
			obstacles.append({"kind": "chimney", "rect": Rect2(hx + 26, GROUND_Y - 196, 34, 76)})
		else:
			obstacles.append({"kind": "tree", "rect": Rect2(hx - 46, GROUND_Y - 190, 92, 190)})
	_reset_plane()
	msg = "Delivery %d: land the letter in the mailbox!" % level
	msg_t = 3.0
	_update_hud()

func _update_hud() -> void:
	ctx.set_hud("DELIVERY %d/5   PLANES %d" % [level, planes])

func _reset_plane() -> void:
	phase = "aim"
	phase_t = 0.0
	plane_pos = START
	plane_vel = Vector2.ZERO
	plane_rot = 0.0
	dragging = false
	delivered = false
	trail = []
	var wrng := RandomNumberGenerator.new()
	wrng.seed = 3300 + level * 101 + throw_no * 17
	wind = wrng.randf_range(-55.0, 55.0) * (0.6 + float(level) * 0.18)

func aim_vector() -> Vector2:
	# launch velocity implied by the current drag-back
	var pull := START - drag_pos
	if pull.length() > 270.0:
		pull = pull.normalized() * 270.0
	return pull * 3.1

func launch(vel: Vector2) -> bool:
	if phase != "aim" or vel.length() < 120.0:
		return false
	phase = "flying"
	plane_vel = vel
	plane_rot = vel.angle()
	dragging = false
	throw_no += 1
	ctx.sfx("jump", 1.15)
	msg = "Away it goes!"
	msg_t = 1.4
	return true

func _add_puffs(p: Vector2, n: int, col: Color) -> void:
	for i in range(n):
		puffs.append({"pos": p + Vector2(rng.randf_range(-14, 14), rng.randf_range(-10, 10)),
			"vel": Vector2(rng.randf_range(-50, 50), rng.randf_range(-80, -20)), "t": 0.0, "col": col})

func _in_thermal(p: Vector2) -> bool:
	for tx in thermals:
		if absf(p.x - float(tx)) < 58.0 and p.y > 150.0 and p.y < GROUND_Y:
			return true
	return false

func _step_plane(delta: float) -> void:
	if phase != "flying":
		return
	plane_vel.y += GRAVITY * delta
	plane_vel.x += wind * delta
	if _in_thermal(plane_pos):
		plane_vel.y -= 780.0 * delta
		plane_vel.y = maxf(plane_vel.y, -215.0)
		if rng.randf() < 0.5:
			puffs.append({"pos": plane_pos + Vector2(rng.randf_range(-24, 24), 16),
				"vel": Vector2(0, -120), "t": 0.0, "col": Color(1.0, 0.75, 0.40, 0.8)})
	# gentle air drag keeps flights floaty, paper-style
	plane_vel *= (1.0 - 0.10 * delta)
	# cap speed
	if plane_vel.length() > 980.0:
		plane_vel = plane_vel.normalized() * 980.0
	plane_pos += plane_vel * delta
	plane_rot = lerpf(plane_rot, plane_vel.angle(), clampf(delta * 7.0, 0.0, 1.0))
	trail.append({"pos": plane_pos, "t": 0.0})
	if trail.size() > 42:
		trail.remove_at(0)
	# mailbox slot check (generous mouth)
	var slot := mailbox + Vector2(0, -104)
	if plane_pos.distance_to(slot) < 58.0:
		_deliver(slot)
		return
	# obstacle collision
	for ob in obstacles:
		var d: Dictionary = ob
		var r: Rect2 = d.rect
		var hit := false
		if str(d.kind) == "tree":
			var canopy := Vector2(r.get_center().x, r.position.y + 52)
			hit = plane_pos.distance_to(canopy) < 58.0 or \
				Rect2(r.get_center().x - 13, r.position.y + 80, 26, 110).has_point(plane_pos)
		else:
			hit = r.grow(-4).has_point(plane_pos)
		if hit:
			_crash("Bonk! Into the %s." % str(d.kind))
			return
	# ground / out of bounds
	if plane_pos.y >= GROUND_Y - 6.0:
		plane_pos.y = GROUND_Y - 6.0
		if absf(plane_pos.x - mailbox.x) < 70.0:
			_deliver(slot)
		else:
			_crash("Landed in the grass. So close!" if absf(plane_pos.x - mailbox.x) < 190.0
				else "Down in the grass.")
	elif plane_pos.x > 1330.0 or plane_pos.x < -60.0 or plane_pos.y < 40.0:
		_crash("It flew away with the wind!")

func _deliver(slot: Vector2) -> void:
	delivered = true
	phase = "landed"
	phase_t = 1.8
	var dist := plane_pos.distance_to(slot)
	var gain := 300 + int(clampf(220.0 - dist * 2.2, 0.0, 220.0)) + planes * 40
	ctx.add_score(gain)
	ctx.sfx("coin")
	ctx.sfx("win")
	msg = "Delivered! +%d" % gain
	msg_t = 1.8
	plane_pos = slot + Vector2(0, 6)
	plane_rot = 0.0
	_add_puffs(slot, 12, Color(0.45, 0.95, 0.60, 0.9))

func _crash(text: String) -> void:
	phase = "landed"
	phase_t = 1.6
	planes -= 1
	ctx.sfx("hit")
	msg = text
	msg_t = 1.8
	_add_puffs(plane_pos, 8, Color(0.85, 0.85, 0.88, 0.9))
	_update_hud()

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	var kept_t: Array = []
	for t in trail:
		var d: Dictionary = t
		d["t"] = float(d.t) + delta
		if float(d.t) < 0.55:
			kept_t.append(d)
	trail = kept_t
	var kept_p: Array = []
	for pf in puffs:
		var d: Dictionary = pf
		d["t"] = float(d.t) + delta
		var p: Vector2 = d.pos
		var v: Vector2 = d.vel
		d["pos"] = p + v * delta
		if float(d.t) < 0.9:
			kept_p.append(d)
	puffs = kept_p
	if phase == "flying":
		_step_plane(delta)
	elif phase == "landed":
		phase_t -= delta
		if phase_t <= 0.0:
			if delivered:
				level += 1
				if level > 5:
					ctx.end_game(true, "POSTAL LEGEND!")
				else:
					_load_level()
			elif planes <= 0:
				ctx.end_game(false, "OUT OF PLANES!")
			else:
				_reset_plane()
				msg = "%d plane(s) left. Drag back and flick!" % planes
				msg_t = 2.2

func handle_input(event: InputEvent) -> void:
	if phase != "aim":
		return
	if is_press(event):
		dragging = true
		drag_pos = press_pos(event)
	elif event is InputEventScreenDrag and dragging:
		drag_pos = event.position
	elif is_release(event) and dragging:
		drag_pos = press_pos(event)
		var vel := aim_vector()
		dragging = false
		if not launch(vel):
			msg = "Drag further back, then release!"
			msg_t = 1.6
			ctx.sfx("ui")

func smoke_exercise() -> Dictionary:
	# flick the plane and step the physics; verify it actually flew
	var start_pos := plane_pos
	if not launch(Vector2(560, -330)):
		return {"ok": false}
	for i in range(6):
		_step_plane(0.05)
	var moved := plane_pos.distance_to(start_pos)
	var ok: bool = phase == "flying" and moved > 60.0
	return {"ok": ok, "moved": int(moved), "level": level, "score": ctx.score}

# --- drawing ---
func _draw_plane(p: Vector2, rot: float, s: float) -> void:
	var pts := PackedVector2Array()
	var shape := [Vector2(46, 0), Vector2(-38, -24), Vector2(-22, 0), Vector2(-38, 26)]
	for v in shape:
		var vv: Vector2 = v
		pts.append(p + vv.rotated(rot) * s)
	draw_colored_polygon(pts, Color(1, 1, 1))
	var fold := PackedVector2Array([p + Vector2(46, 0).rotated(rot) * s,
		p + Vector2(-22, 0).rotated(rot) * s, p + Vector2(-38, 26).rotated(rot) * s])
	draw_colored_polygon(fold, Color(0.82, 0.88, 0.98))
	draw_line(p + Vector2(46, 0).rotated(rot) * s, p + Vector2(-22, 0).rotated(rot) * s,
		Color(0.55, 0.65, 0.85), 3.0, true)
	# red stamp stripe
	circ(p + Vector2(8, -4).rotated(rot) * s, 7.0 * s, Color(0.95, 0.40, 0.35))

func _draw() -> void:
	grad_bg(Color(0.55, 0.82, 1.0), Color(0.85, 0.95, 1.0))
	# sun + clouds
	circ(Vector2(1160, 150), 52, Color(1.0, 0.90, 0.45, 0.35))
	circ(Vector2(1160, 150), 38, Color(1.0, 0.92, 0.55))
	for i in range(6):
		var cx := fmod(float(i * 307 + 90) + time * (9.0 + i * 2.0), 1440.0) - 80.0
		var cy := 130.0 + fmod(float(i * 67), 150.0)
		for off in [Vector2(0, 0), Vector2(44, 8), Vector2(-44, 10), Vector2(10, -16)]:
			var o: Vector2 = off
			circ(Vector2(cx, cy) + o, 30.0 - absf(o.x) * 0.22, Color(1, 1, 1, 0.92))
	# distant hills
	for i in range(5):
		var hx := float(i) * 330.0 - 60.0
		draw_arc(Vector2(hx, GROUND_Y + 130), 300.0, PI, TAU, 40, Color(0.62, 0.86, 0.62), 150.0, true)
	# thermal columns: shimmering band + rising spirals
	for tx in thermals:
		var x := float(tx)
		draw_rect(Rect2(x - 56, 150, 112, GROUND_Y - 150), Color(1.0, 0.78, 0.40, 0.13))
		for i in range(7):
			var yy := GROUND_Y - fmod(time * 130.0 + float(i) * 74.0, GROUND_Y - 170.0)
			var xx := x + sin(time * 3.2 + float(i) * 1.7) * 30.0
			draw_arc(Vector2(xx, yy), 17.0, PI * 0.1, PI * 1.25, 18,
				Color(1.0, 0.72, 0.32, 0.75), 5.0, true)
		txt("THERMAL", x, GROUND_Y + 34, 22, Color(0.85, 0.52, 0.18), 150)
	# ground
	draw_rect(Rect2(0, GROUND_Y, 1280, 80), Color(0.42, 0.78, 0.42))
	draw_rect(Rect2(0, GROUND_Y, 1280, 14), Color(0.55, 0.88, 0.50))
	for i in range(46):
		var gx := fmod(float(i * 149 + 31), 1260.0) + 10.0
		draw_line(Vector2(gx, GROUND_Y + 26 + fmod(float(i * 23), 40.0)),
			Vector2(gx + 4, GROUND_Y + 12 + fmod(float(i * 23), 40.0)),
			Color(0.34, 0.68, 0.36), 3.5, true)
	for i in range(14):
		var fx := fmod(float(i * 211 + 77), 1240.0) + 20.0
		var fy := GROUND_Y + 34.0 + fmod(float(i * 41), 36.0)
		circ(Vector2(fx, fy), 6, Color(1.0, 0.62, 0.78) if i % 2 == 0 else Color(1.0, 0.90, 0.45))
		circ(Vector2(fx, fy), 2.6, Color.WHITE)
	# launch hill + post office sign
	draw_colored_polygon(PackedVector2Array([Vector2(0, GROUND_Y), Vector2(0, 470),
		Vector2(150, 448), Vector2(300, GROUND_Y)]), Color(0.48, 0.82, 0.46))
	rr(Rect2(52, 500, 196, 58), Color(0.55, 0.36, 0.20), 12)
	txt("POST OFFICE", 150, 538, 28, Color(1.0, 0.94, 0.80), 190)
	draw_line(Vector2(150, 558), Vector2(150, GROUND_Y), Color(0.45, 0.30, 0.17), 12.0, true)
	# obstacles
	for ob in obstacles:
		var d: Dictionary = ob
		var r: Rect2 = d.rect
		if str(d.kind) == "house":
			rr(r, Color(0.98, 0.88, 0.72), 6)
			draw_colored_polygon(PackedVector2Array([r.position + Vector2(-14, 6),
				r.position + Vector2(r.size.x * 0.5, -58), r.position + Vector2(r.size.x + 14, 6)]),
				Color(0.82, 0.38, 0.32))
			rr(Rect2(r.get_center().x - 20, r.position.y + 58, 40, 70), Color(0.45, 0.30, 0.18), 8)
			rr(Rect2(r.position + Vector2(14, 30), Vector2(34, 34)), Color(0.65, 0.88, 1.0), 6)
			rr(Rect2(r.position + Vector2(r.size.x - 48, 30), Vector2(34, 34)), Color(0.65, 0.88, 1.0), 6)
		elif str(d.kind) == "chimney":
			rr(r, Color(0.72, 0.42, 0.36), 5)
			rr(Rect2(r.position + Vector2(-5, -12), Vector2(r.size.x + 10, 16)), Color(0.60, 0.34, 0.30), 5)
			for i in range(3):
				var sy := r.position.y - 30.0 - fmod(time * 34.0 + float(i) * 30.0, 90.0)
				circ(Vector2(r.get_center().x + sin(time + i * 2.0) * 8.0, sy),
					11.0 + float(i) * 4.0, Color(1, 1, 1, 0.55))
		else:  # tree
			var cx := r.get_center().x
			rr(Rect2(cx - 13, GROUND_Y - 112, 26, 112), Color(0.48, 0.33, 0.20), 8)
			var canopy := Vector2(cx, r.position.y + 52)
			circ(canopy, 60, Color(0.30, 0.68, 0.36))
			circ(canopy + Vector2(-38, 26), 42, Color(0.36, 0.74, 0.40))
			circ(canopy + Vector2(38, 26), 42, Color(0.36, 0.74, 0.40))
			circ(canopy + Vector2(-14, -22), 40, Color(0.44, 0.80, 0.46))
			for i in range(6):
				var a := float(i) * 1.13 + 0.4
				circ(canopy + Vector2(cos(a), sin(a)) * 42.0, 7, Color(0.95, 0.35, 0.35))
	# mailbox
	var mb := mailbox
	draw_line(mb + Vector2(0, 0), mb + Vector2(0, -72), Color(0.40, 0.28, 0.17), 14.0, true)
	rr(Rect2(mb + Vector2(-52, -140), Vector2(104, 76)), Color(0.90, 0.28, 0.30), 16)
	draw_arc(mb + Vector2(0, -138), 52.0, PI, TAU, 28, Color(0.90, 0.28, 0.30), 26.0, true)
	rr(Rect2(mb + Vector2(-38, -118), Vector2(76, 16)), Color(0.25, 0.10, 0.14), 8)
	txt("MAIL", mb.x, mb.y - 76, 27, Color.WHITE, 100)
	# flag up when delivered
	var flag_y := -168.0 if delivered else -118.0
	draw_line(mb + Vector2(56, -70), mb + Vector2(56, flag_y), Color(0.85, 0.85, 0.88), 6.0, true)
	draw_colored_polygon(PackedVector2Array([mb + Vector2(56, flag_y), mb + Vector2(92, flag_y + 11),
		mb + Vector2(56, flag_y + 22)]), Color(1.0, 0.82, 0.30))
	ring(mb + Vector2(0, -104), 62.0 + sin(time * 3.4) * 5.0, Color(1.0, 0.85, 0.40, 0.55), 4.0)
	# aim trajectory preview
	if phase == "aim":
		if dragging:
			var vel := aim_vector()
			var p := START
			var v := vel
			for i in range(26):
				v.y += GRAVITY * 0.085
				v.x += wind * 0.085
				p += v * 0.085
				if p.y > GROUND_Y:
					break
				circ(p, 7.0 - float(i) * 0.16, Color(1, 1, 1, 0.85 - float(i) * 0.028))
			draw_line(START, drag_pos, Color(0.95, 0.45, 0.35, 0.8), 5.0, true)
			circ(drag_pos, 15, Color(0.95, 0.45, 0.35, 0.85))
			var power := clampf(vel.length() / 837.0, 0.0, 1.0)
			rr(Rect2(60, 560, 180, 22), Color(0, 0, 0, 0.30), 11)
			rr(Rect2(64, 564, 172.0 * power, 14),
				Color(0.45, 0.90, 0.50) if power < 0.7 else Color(0.98, 0.55, 0.30), 7)
			txt("POWER", 150, 552, 22, Color(0.20, 0.35, 0.55), 160)
		else:
			var bob := sin(time * 2.6) * 5.0
			txt("Drag back + release!", START.x + 40, START.y - 78 + bob, 30,
				Color(0.16, 0.34, 0.58), 340)
	# trail + plane
	for t in trail:
		var d: Dictionary = t
		var p: Vector2 = d.pos
		circ(p, 5.0, Color(1, 1, 1, clampf(0.65 - float(d.t), 0.0, 0.65)))
	if phase == "aim":
		_draw_plane(START + Vector2(0, sin(time * 2.6) * 4.0), -0.12, 1.0)
	else:
		_draw_plane(plane_pos, plane_rot, 1.0)
	# puffs
	for pf in puffs:
		var d: Dictionary = pf
		var p: Vector2 = d.pos
		var col: Color = d.col
		col.a *= clampf(1.0 - float(d.t) / 0.9, 0.0, 1.0)
		circ(p, 12.0 + float(d.t) * 22.0, col)
	# wind indicator
	rr(Rect2(486, 104, 308, 56), Color(0.08, 0.24, 0.46, 0.72), 18)
	var wdir := signf(wind)
	var wlen := clampf(absf(wind) * 1.5, 8.0, 92.0)
	txt("WIND", 560, 142, 28, Color.WHITE, 110)
	if absf(wind) < 7.0:
		txt("calm", 700, 142, 28, Color(0.80, 0.95, 1.0), 120)
	else:
		var ax := 660.0
		draw_line(Vector2(ax, 132), Vector2(ax + wdir * wlen, 132), Color(0.55, 0.95, 1.0), 7.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(ax + wdir * (wlen + 18), 132),
			Vector2(ax + wdir * wlen, 120), Vector2(ax + wdir * wlen, 144)]), Color(0.55, 0.95, 1.0))
	# planes remaining icons
	for i in range(3):
		_draw_plane(Vector2(92 + i * 76, 132), -0.15, 0.62 if i < planes else 0.4)
		if i >= planes:
			draw_line(Vector2(66 + i * 76, 112), Vector2(118 + i * 76, 152),
				Color(0.90, 0.35, 0.32, 0.9), 6.0, true)
	# message pill
	if msg_t > 0.0 and msg != "":
		rr(Rect2(340, 664, 600, 48), Color(0.08, 0.24, 0.46, 0.90), 18)
		txt(msg, 640, 698, 27, Color.WHITE, 590)
	if phase == "landed" and delivered:
		txt("DELIVERED!", 640, 300, 56, Color(0.20, 0.72, 0.38), 700)

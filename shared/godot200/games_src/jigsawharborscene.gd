extends "res://scripts/game_base.gd"
## Jigsaw Harbor Scene — landscape 1280x720. Each piece is a fragment of a
## procedural harbor picture (sampled subcells: sky, sun, mountains, sea,
## boat, lighthouse). Drag pieces from the tray into the frame; some start
## rotated, so tap the picked piece or ROTATE to turn it. A piece snaps
## only into its own cell upright. 3 scenes: 3x3, 4x3, 5x4.

var scene_i: int = 1
var cols: int = 3
var rows: int = 3
var pieces: Array = []  # {col,row,pos,rot,placed}
var selected: int = -1
var dragging: int = -1
var drag_off: Vector2 = Vector2.ZERO
var press_at: Vector2 = Vector2.ZERO
var press_time: float = 0.0
var was_selected: bool = false
var state: String = "play"  # play | banner | done
var state_t: float = 0.0
var elapsed: float = 0.0
var wrong: int = 0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

const GRIDS: Array = [[3, 3], [4, 3], [5, 4]]
const SCENE_NAMES: Array = ["SUNRISE HARBOR", "MIDDAY BAY", "DUSK LIGHTHOUSE"]
const FRAME := Rect2(56, 138, 624, 432)
const TRAY := Rect2(716, 138, 524, 432)
const ROTATE_RECT := Rect2(716, 592, 250, 64)
const SHUFFLE_RECT := Rect2(990, 592, 250, 64)

func meta() -> Dictionary:
	return {"title": "Jigsaw Harbor Scene", "tagline": "Piece the harbor back together.",
		"howto": ["Drag picture pieces from the tray into the frame.",
			"Some pieces are turned: tap the picked piece or ROTATE.",
			"A piece only snaps into its own spot, upright.",
			"Finish all 3 harbor scenes. Watch the clock!"],
		"bg": Color(0.12, 0.24, 0.42), "accent": Color(0.98, 0.72, 0.30),
		"accent2": Color(0.35, 0.80, 0.90)}

func start_game() -> void:
	scene_i = 1
	elapsed = 0.0
	wrong = 0
	particles = []
	_setup_scene()
	msg = "Scene 1: SUNRISE HARBOR. Drag pieces into the frame!"
	msg_t = 3.0

func _tile() -> Vector2:
	return Vector2(FRAME.size.x / float(cols), FRAME.size.y / float(rows))

func _cell_center(c: int, r: int) -> Vector2:
	var t: Vector2 = _tile()
	return FRAME.position + Vector2((float(c) + 0.5) * t.x, (float(r) + 0.5) * t.y)

func _tray_center(slot: int) -> Vector2:
	var per_row: int = 4
	var n: int = pieces.size()
	var rows_needed: int = int(ceil(float(maxi(n, 1)) / float(per_row)))
	var sx: float = TRAY.position.x + 66.0 + float(slot % per_row) * 130.0
	var sy: float = TRAY.position.y + TRAY.size.y * (float(slot / per_row) + 0.5) \
		/ float(maxi(rows_needed, 1))
	return Vector2(sx, sy)

func _tray_scale() -> float:
	var t: Vector2 = _tile()
	return minf(116.0 / t.x, 80.0 / t.y)

func _setup_scene() -> void:
	var dims: Array = GRIDS[scene_i - 1]
	cols = int(dims[0])
	rows = int(dims[1])
	selected = -1
	dragging = -1
	state = "play"
	pieces = []
	for r in range(rows):
		for c in range(cols):
			pieces.append({"col": c, "row": r, "pos": Vector2.ZERO,
				"rot": 0, "placed": false})
	pieces.shuffle()
	for i in range(pieces.size()):
		var p: Dictionary = pieces[i]
		p["pos"] = _tray_center(i)
		# about half the pieces start turned
		if rng.randf() < 0.5:
			p["rot"] = rng.randi_range(1, 3)
		pieces[i] = p
	_update_hud()

func _placed_count() -> int:
	var n: int = 0
	for p in pieces:
		var d: Dictionary = p
		if bool(d["placed"]):
			n += 1
	return n

func _time_str() -> String:
	var s: int = int(elapsed)
	return "%d:%02d" % [s / 60, s % 60]

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("SCENE %d/3   PIECES %d/%d   TIME %s   MISSES %d" % [scene_i,
		_placed_count(), pieces.size(), _time_str(), wrong])

func _sfx(n: String, pitch: float = 1.0) -> void:
	if ctx != null:
		ctx.sfx(n, pitch)

func _say(s: String, t: float = 2.2) -> void:
	msg = s
	msg_t = t

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-200, 200),
			rng.randf_range(-300, -50)), "t": 0.0, "col": col})

# --- procedural harbor picture ---
func _in_tri(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var d1: float = (p.x - b.x) * (a.y - b.y) - (a.x - b.x) * (p.y - b.y)
	var d2: float = (p.x - c.x) * (b.y - c.y) - (b.x - c.x) * (p.y - c.y)
	var d3: float = (p.x - a.x) * (c.y - a.y) - (c.x - a.x) * (p.y - a.y)
	var neg: bool = d1 < 0.0 or d2 < 0.0 or d3 < 0.0
	var pos: bool = d1 > 0.0 or d2 > 0.0 or d3 > 0.0
	return not (neg and pos)

func color_at(u: float, v: float) -> Color:
	var p: Vector2 = Vector2(u, v)
	# per-scene variation
	var sun_x: float = [0.22, 0.78, 0.50][scene_i - 1]
	var sun_y: float = [0.30, 0.16, 0.38][scene_i - 1]
	var lh_x: float = [0.86, 0.08, 0.88][scene_i - 1]
	var boat_x: float = [0.42, 0.55, 0.34][scene_i - 1]
	var sky_top: Color = [Color(0.98, 0.62, 0.38), Color(0.35, 0.68, 0.95),
		Color(0.30, 0.26, 0.55)][scene_i - 1]
	var sky_bot: Color = [Color(0.99, 0.85, 0.55), Color(0.75, 0.90, 0.98),
		Color(0.95, 0.55, 0.42)][scene_i - 1]
	var sea_top: Color = [Color(0.25, 0.62, 0.72), Color(0.16, 0.55, 0.80),
		Color(0.20, 0.32, 0.58)][scene_i - 1]
	var sea_bot: Color = [Color(0.12, 0.38, 0.55), Color(0.08, 0.34, 0.62),
		Color(0.10, 0.18, 0.38)][scene_i - 1]
	var col: Color
	if v < 0.58:
		col = sky_top.lerp(sky_bot, clampf(v / 0.58, 0.0, 1.0))
	else:
		col = sea_top.lerp(sea_bot, clampf((v - 0.58) / 0.42, 0.0, 1.0))
	# sun + glow
	var sd: float = Vector2((u - sun_x) * 1.45, v - sun_y).length()
	if sd < 0.085:
		col = Color(1.0, 0.92, 0.55)
	elif sd < 0.14:
		col = col.lerp(Color(1.0, 0.85, 0.45), 0.55)
	# clouds
	for i in range(3):
		var cx: float = 0.18 + float(i) * 0.32 + float(scene_i) * 0.04
		var cy: float = 0.12 + float(i % 2) * 0.09
		var cd: float = Vector2((u - cx) * 2.6, (v - cy) * 6.0).length()
		if cd < 0.30:
			col = col.lerp(Color(1, 1, 1), 0.75)
	# mountains
	var ridge: float = 0.46 - 0.10 * absf(sin(u * 9.0 + float(scene_i) * 1.7)) \
		- 0.05 * sin(u * 23.0)
	if v > ridge and v < 0.60:
		col = Color(0.32, 0.42, 0.52) if scene_i != 3 else Color(0.26, 0.28, 0.44)
		if v < ridge + 0.035:
			col = Color(0.95, 0.97, 1.0)  # snow line
	# sea sparkle
	if v >= 0.58 and sin(u * 90.0 + v * 60.0) > 0.86:
		col = col.lerp(Color(1, 1, 1), 0.5)
	# sun reflection on water
	if v >= 0.58 and absf(u - sun_x) < 0.045 and sin(v * 70.0) > 0.1:
		col = col.lerp(Color(1.0, 0.82, 0.42), 0.55)
	# lighthouse on its rock
	if u > lh_x - 0.05 and u < lh_x + 0.11 and v > 0.56 and v < 0.66:
		col = Color(0.38, 0.36, 0.40)  # rock
	if u > lh_x and u < lh_x + 0.055 and v > 0.30 and v < 0.60:
		var stripe: int = int(v * 22.0) % 2
		col = Color(0.92, 0.30, 0.28) if stripe == 0 else Color(0.97, 0.96, 0.92)
	if u > lh_x - 0.008 and u < lh_x + 0.063 and v > 0.255 and v < 0.305:
		col = Color(1.0, 0.88, 0.40)  # lamp room
	if u > lh_x - 0.014 and u < lh_x + 0.069 and v > 0.225 and v < 0.258:
		col = Color(0.25, 0.22, 0.30)  # roof
	# sailboat
	var mast_x: float = boat_x
	if absf(u - mast_x) < 0.006 and v > 0.52 and v < 0.78:
		col = Color(0.35, 0.24, 0.15)
	if _in_tri(p, Vector2(mast_x + 0.012, 0.54), Vector2(mast_x + 0.012, 0.76),
			Vector2(mast_x + 0.115, 0.76)):
		col = Color(0.99, 0.97, 0.90)
	if _in_tri(p, Vector2(mast_x - 0.012, 0.58), Vector2(mast_x - 0.012, 0.76),
			Vector2(mast_x - 0.085, 0.76)):
		col = Color(0.95, 0.55, 0.30)
	if v > 0.76 and v < 0.83 and u > mast_x - 0.11 + (v - 0.76) * 0.9 \
			and u < mast_x + 0.13 - (v - 0.76) * 0.9:
		col = Color(0.72, 0.30, 0.22)  # hull
	# foreground dock posts
	if v > 0.90 and (absf(u - 0.10) < 0.012 or absf(u - 0.92) < 0.012):
		col = Color(0.40, 0.28, 0.17)
	return col

func _try_snap(idx: int) -> bool:
	var p: Dictionary = pieces[idx]
	if bool(p["placed"]):
		return false
	var pos: Vector2 = p["pos"]
	var target: Vector2 = _cell_center(int(p["col"]), int(p["row"]))
	var t: Vector2 = _tile()
	if pos.distance_to(target) <= maxf(t.x, t.y) * 0.48 and int(p["rot"]) % 4 == 0:
		p["pos"] = target
		p["placed"] = true
		pieces[idx] = p
		if ctx != null:
			ctx.add_score(70)
		_burst(target, Color(1.0, 0.88, 0.40), 12)
		_update_hud()
		if _placed_count() >= pieces.size():
			var bonus: int = maxi(600 - int(elapsed) * 2 - wrong * 25, 150) \
				+ scene_i * 100
			if ctx != null:
				ctx.add_score(bonus)
			_sfx("win", 1.1)
			state = "banner"
			state_t = 2.2
			_say("%s COMPLETE in %s! Bonus +%d" % [str(SCENE_NAMES[scene_i - 1]),
				_time_str(), bonus], 2.2)
		else:
			_sfx("good")
			_say("Piece home! %d to go." % (pieces.size() - _placed_count()), 1.3)
		return true
	return false

func _return_to_tray(idx: int) -> void:
	# find a free tray slot: the piece's own index order among unplaced
	var slot: int = 0
	for j in range(pieces.size()):
		var d: Dictionary = pieces[j]
		if bool(d["placed"]):
			continue
		if j == idx:
			break
		slot += 1
	# keep total slots stable by using original count layout
	var p: Dictionary = pieces[idx]
	p["pos"] = _tray_center(slot)
	pieces[idx] = p

func _rotate_selected() -> void:
	if selected < 0 or selected >= pieces.size():
		_say("Pick a tray piece first, then ROTATE.")
		_sfx("bad", 0.8)
		return
	var p: Dictionary = pieces[selected]
	if bool(p["placed"]):
		return
	p["rot"] = (int(p["rot"]) + 1) % 4
	pieces[selected] = p
	_sfx("pop", 1.15)

func _piece_at(pos: Vector2) -> int:
	var t: Vector2 = _tile()
	var half: Vector2 = t * 0.5 * _tray_scale() + Vector2(10, 10)
	for k in range(pieces.size() - 1, -1, -1):
		var p: Dictionary = pieces[k]
		if bool(p["placed"]):
			continue
		var ppos: Vector2 = p["pos"]
		if absf(pos.x - ppos.x) <= half.x + 26.0 \
				and absf(pos.y - ppos.y) <= half.y + 26.0:
			return k
	return -1

func process_game(delta: float) -> void:
	time += delta
	if msg_t > 0.0:
		msg_t -= delta
	if state == "play":
		elapsed += delta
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
		if float(d["t"]) < 0.9:
			kept.append(d)
	particles = kept
	if state == "banner":
		state_t -= delta
		if state_t <= 0.0:
			if scene_i >= 3:
				state = "done"
				if ctx != null:
					ctx.end_game(true, "HARBOR RESTORED!")
			else:
				scene_i += 1
				_setup_scene()
				_say("Scene %d: %s (%dx%d)!" % [scene_i,
					str(SCENE_NAMES[scene_i - 1]), cols, rows], 2.6)

func handle_input(event: InputEvent) -> void:
	if state != "play":
		return
	if is_press(event):
		var pos: Vector2 = press_pos(event)
		if ROTATE_RECT.has_point(pos):
			_rotate_selected()
			return
		if SHUFFLE_RECT.has_point(pos):
			_setup_scene()
			_say("Tray reshuffled. Scene %d again!" % scene_i)
			_sfx("tap")
			return
		var idx: int = _piece_at(pos)
		if idx >= 0:
			was_selected = idx == selected
			selected = idx
			press_at = pos
			press_time = time
			var p: Dictionary = pieces[idx]
			pieces.remove_at(idx)
			pieces.append(p)
			dragging = pieces.size() - 1
			selected = dragging
			var ppos: Vector2 = p["pos"]
			drag_off = ppos - pos
			_sfx("tap", 1.05)
	elif event is InputEventScreenDrag and dragging >= 0:
		var pos2: Vector2 = press_pos(event)
		var p2: Dictionary = pieces[dragging]
		p2["pos"] = Vector2(clampf(pos2.x + drag_off.x, 70.0, W - 70.0),
			clampf(pos2.y + drag_off.y, 140.0, H - 60.0))
		pieces[dragging] = p2
	elif is_release(event):
		if dragging >= 0:
			var pos3: Vector2 = press_pos(event)
			var tapped: bool = pos3.distance_to(press_at) < 14.0 \
				and time - press_time < 0.45
			if tapped and was_selected:
				_rotate_selected()
				_return_to_tray(dragging)
			elif tapped:
				_return_to_tray(dragging)
				_say("Picked! Drag it in, tap again or ROTATE to turn.", 1.6)
			elif not _try_snap(dragging):
				var p3: Dictionary = pieces[dragging]
				var ppos3: Vector2 = p3["pos"]
				if FRAME.grow(30).has_point(ppos3):
					wrong += 1
					_update_hud()
					if int(p3["rot"]) % 4 != 0:
						_say("That piece is turned - rotate it upright!")
					else:
						_say("Wrong spot for that piece. Misses: %d" % wrong)
					_sfx("bad")
				_return_to_tray(dragging)
			else:
				selected = -1
			dragging = -1

func smoke_exercise() -> Dictionary:
	# Place every piece upright into its own cell; scene must complete.
	var snapped: int = 0
	for idx in range(pieces.size()):
		var p: Dictionary = pieces[idx]
		p["rot"] = 0
		p["pos"] = _cell_center(int(p["col"]), int(p["row"]))
		pieces[idx] = p
		if _try_snap(idx):
			snapped += 1
	var ok: bool = snapped == pieces.size() and _placed_count() == pieces.size()
	return {"ok": ok, "snapped": snapped, "total": pieces.size(),
		"scene": scene_i}

# --- drawing ---
func _draw_piece(idx: int, scale_f: float) -> void:
	var p: Dictionary = pieces[idx]
	var center: Vector2 = p["pos"]
	var t: Vector2 = _tile() * scale_f
	var rot: int = int(p["rot"]) % 4
	var ang: float = float(rot) * PI / 2.0
	var sub_x: int = 7
	var sub_y: int = 6
	for j in range(sub_y):
		for i in range(sub_x):
			var u: float = (float(int(p["col"])) + (float(i) + 0.5) / float(sub_x)) \
				/ float(cols)
			var v: float = (float(int(p["row"])) + (float(j) + 0.5) / float(sub_y)) \
				/ float(rows)
			var col: Color = color_at(u, v)
			var x0: float = -t.x * 0.5 + t.x * float(i) / float(sub_x)
			var y0: float = -t.y * 0.5 + t.y * float(j) / float(sub_y)
			var x1: float = -t.x * 0.5 + t.x * float(i + 1) / float(sub_x)
			var y1: float = -t.y * 0.5 + t.y * float(j + 1) / float(sub_y)
			var pts: PackedVector2Array = PackedVector2Array([
				center + Vector2(x0, y0).rotated(ang),
				center + Vector2(x1, y0).rotated(ang),
				center + Vector2(x1, y1).rotated(ang),
				center + Vector2(x0, y1).rotated(ang)])
			draw_colored_polygon(pts, col)
	# border + jigsaw nub on the top edge (rotates with the piece)
	var corners: Array = [Vector2(-t.x, -t.y) * 0.5, Vector2(t.x, -t.y) * 0.5,
		Vector2(t.x, t.y) * 0.5, Vector2(-t.x, t.y) * 0.5]
	var edge: Color = Color(1, 1, 1, 0.95) if idx == selected and not bool(p["placed"]) \
		else Color(0.10, 0.14, 0.24, 0.75)
	for i in range(4):
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		draw_line(center + a.rotated(ang), center + b.rotated(ang), edge,
			5.0 if idx == selected else 3.0, true)
	var nub_c: Vector2 = center + Vector2(0, -t.y * 0.5).rotated(ang)
	var mid_u: float = (float(int(p["col"])) + 0.5) / float(cols)
	var mid_v: float = float(int(p["row"])) / float(rows)
	circ(nub_c, minf(t.x, t.y) * 0.14, color_at(mid_u, clampf(mid_v, 0.02, 0.98)))
	ring(nub_c, minf(t.x, t.y) * 0.14, edge, 3.0)

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.10, 0.20, 0.38), Color(0.16, 0.34, 0.52))
	# harbor backdrop silhouettes + gulls
	for i in range(5):
		var gx: float = 140.0 + float(i) * 260.0 + sin(time * 0.8 + float(i)) * 14.0
		var gy: float = 118.0 + float(i % 2) * 16.0
		draw_arc(Vector2(gx - 13, gy), 13, PI * 1.15, PI * 1.85, 12,
			Color(1, 1, 1, 0.75), 3.5, true)
		draw_arc(Vector2(gx + 13, gy), 13, PI * 1.15, PI * 1.85, 12,
			Color(1, 1, 1, 0.75), 3.5, true)
	# picture frame
	rr(FRAME.grow(18), Color(0.48, 0.32, 0.18), 16)
	rr(FRAME.grow(8), Color(0.85, 0.68, 0.35), 12)
	rr(FRAME, Color(0.16, 0.26, 0.40), 6)
	var t: Vector2 = _tile()
	for r in range(rows):
		for c in range(cols):
			var cr: Rect2 = Rect2(FRAME.position + Vector2(float(c) * t.x,
				float(r) * t.y), t).grow(-2.0)
			rr_outline(cr, Color(1, 1, 1, 0.20), 6, 2)
			# faint ghost of the finished picture
			var ghost: Color = color_at((float(c) + 0.5) / float(cols),
				(float(r) + 0.5) / float(rows))
			rr(cr, Color(ghost.r, ghost.g, ghost.b, 0.16), 6)
	txt(str(SCENE_NAMES[scene_i - 1]), FRAME.get_center().x, 130, 28,
		Color(1.0, 0.90, 0.60), 560)
	# tray
	rr(TRAY.grow(10), Color(0, 0, 0, 0.34), 18)
	rr_outline(TRAY.grow(10), Color(0.35, 0.80, 0.90, 0.55), 18, 3)
	txt("PIECE TRAY", TRAY.get_center().x, 130, 28, Color(0.75, 0.92, 1.0), 400)
	# placed pieces in frame, then tray pieces, dragged last (array order)
	for idx in range(pieces.size()):
		var p: Dictionary = pieces[idx]
		if bool(p["placed"]):
			_draw_piece(idx, 1.0)
	for idx in range(pieces.size()):
		var p2: Dictionary = pieces[idx]
		if bool(p2["placed"]):
			continue
		_draw_piece(idx, 1.0 if idx == dragging else _tray_scale())
	# buttons + message
	rr(ROTATE_RECT, Color(0.98, 0.72, 0.30) if selected >= 0 else Color(1, 1, 1, 0.22), 16)
	txt("ROTATE", ROTATE_RECT.get_center().x, ROTATE_RECT.get_center().y + 12, 32,
		Color(0.20, 0.12, 0.04) if selected >= 0 else Color(1, 1, 1, 0.8), 244)
	rr(SHUFFLE_RECT, Color(0.35, 0.80, 0.90), 16)
	txt("RESHUFFLE", SHUFFLE_RECT.get_center().x, SHUFFLE_RECT.get_center().y + 12, 32,
		Color.WHITE, 244)
	for p3 in particles:
		var d: Dictionary = p3
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.9
		star(pos, 10.0 * a + 3.0, Color(col.r, col.g, col.b, a), time * 3.0)
	if state == "banner":
		txt("SCENE COMPLETE!", FRAME.get_center().x, 380, 56,
			Color(1.0, 0.92, 0.50), 620)
	var pill: Rect2 = Rect2(56, 592, 624, 64)
	rr(pill, Color(0.06, 0.12, 0.24, 0.94), 16)
	if msg_t > 0.0 and msg != "":
		txt(msg, pill.get_center().x, pill.get_center().y + 10, 26, Color.WHITE, 600)
	else:
		txt("Time %s - misses %d - every piece has one home." % [_time_str(), wrong],
			pill.get_center().x, pill.get_center().y + 10, 26,
			Color(1, 1, 1, 0.95), 600)

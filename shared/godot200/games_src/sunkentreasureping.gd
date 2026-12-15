extends "res://scripts/game_base.gd"
## Sunken Treasure Ping — landscape 1280x720. Fire sonar pings to briefly
## reveal silhouettes on the seabed, then tap to dig up every treasure
## before your digs run out. Rocks and old boots are decoys. 5 dives.

var level: int = 1
var phase: String = "play"      # play | done
var phase_t: float = 0.0
var items: Array = []           # {pos, kind, found, dug} kind: chest/gem/coins/rock/boot
var pings: int = 0
var digs: int = 0
var found: int = 0
var reveal_t: float = 0.0       # seconds of silhouette visibility left
var reveal_max: float = 3.6
var ping_wave_t: float = -1.0   # expanding sonar ring animation
var holes: Array = []           # {pos, t} empty digs
var bubbles: Array = []         # {pos, r, speed}
var sparkles: Array = []        # {pos, t}
var msg: String = ""
var msg_t: float = 0.0
var shake_t: float = 0.0

func meta() -> Dictionary:
	return {"title": "Sunken Treasure Ping", "tagline": "Ping the deep. Dig the gold.",
		"howto": ["Tap PING to reveal silhouettes for a few seconds.",
			"Memorize the treasure, then tap the sand to dig.",
			"Rocks and old boots waste a dig - avoid them!",
			"Find every treasure on 5 dives before digs run out."],
		"bg": Color(0.03, 0.20, 0.38), "accent": Color(0.40, 0.95, 0.90), "accent2": Color(1.0, 0.82, 0.35)}

func start_game() -> void:
	level = 1
	bubbles = []
	for i in range(26):
		bubbles.append({"pos": Vector2(rng.randf_range(20, 1260), rng.randf_range(120, 700)),
			"r": rng.randf_range(3.0, 9.0), "speed": rng.randf_range(22.0, 55.0)})
	_load_level()

func _treasure_count() -> int:
	return [3, 3, 4, 4, 5][level - 1]

func _decoy_count() -> int:
	return [3, 4, 5, 6, 7][level - 1]

func _load_level() -> void:
	phase = "play"
	phase_t = 0.0
	found = 0
	reveal_t = 0.0
	ping_wave_t = -1.0
	holes = []
	sparkles = []
	shake_t = 0.0
	pings = 4 + level / 2
	digs = _treasure_count() + 4
	reveal_max = maxf(2.4, 4.0 - float(level) * 0.3)
	var lrng := RandomNumberGenerator.new()
	lrng.seed = 5200 + level * 104729 % 99991
	items = []
	var kinds := ["chest", "gem", "coins", "chest", "gem"]
	var placed: Array = []
	var total := _treasure_count() + _decoy_count()
	var guard := 0
	while items.size() < total and guard < 600:
		guard += 1
		var p := Vector2(lrng.randf_range(110, 1170), lrng.randf_range(455, 590))
		var ok := true
		for q in placed:
			var qp: Vector2 = q
			if p.distance_to(qp) < 112.0:
				ok = false
		if not ok:
			continue
		placed.append(p)
		var idx := items.size()
		var kind: String
		if idx < _treasure_count():
			kind = kinds[idx % kinds.size()]
		else:
			kind = "rock" if idx % 2 == 0 else "boot"
		items.append({"pos": p, "kind": kind, "found": false, "dug": false})
	# shuffle so treasures are not always placed first in draw order
	for i in range(items.size() - 1, 0, -1):
		var j := lrng.randi_range(0, i)
		var tmp = items[i]
		items[i] = items[j]
		items[j] = tmp
	msg = "Dive %d: %d treasures hidden. Tap PING!" % [level, _treasure_count()]
	msg_t = 3.2
	_update_hud()

func _update_hud() -> void:
	ctx.set_hud("DIVE %d/5   FOUND %d/%d   PINGS %d   DIGS %d" %
		[level, found, _treasure_count(), pings, digs])

func is_treasure(kind: String) -> bool:
	return kind == "chest" or kind == "gem" or kind == "coins"

func do_ping() -> bool:
	if phase != "play" or pings <= 0:
		if phase == "play":
			msg = "No pings left - dig from memory!"
			msg_t = 2.0
			ctx.sfx("bad")
		return false
	pings -= 1
	reveal_t = reveal_max
	ping_wave_t = 0.0
	ctx.sfx("power", 1.2)
	msg = "Ping! Memorize the treasure shapes!"
	msg_t = 2.0
	_update_hud()
	return true

func _add_sparkles(p: Vector2, n: int) -> void:
	for i in range(n):
		sparkles.append({"pos": p + Vector2(rng.randf_range(-46, 46), rng.randf_range(-40, 10)), "t": 0.0})

func dig_at(p: Vector2) -> bool:
	if phase != "play" or digs <= 0:
		return false
	if p.y < 330.0:
		msg = "Dig in the sand, down below!"
		msg_t = 1.6
		ctx.sfx("ui")
		return false
	digs -= 1
	var best := -1
	var best_d := 72.0
	for i in range(items.size()):
		var it: Dictionary = items[i]
		if it.dug:
			continue
		var ip: Vector2 = it.pos
		var d := p.distance_to(ip)
		if d < best_d:
			best_d = d
			best = i
	if best >= 0:
		var it: Dictionary = items[best]
		it["dug"] = true
		var ip: Vector2 = it.pos
		if is_treasure(str(it.kind)):
			it["found"] = true
			items[best] = it
			found += 1
			var gain := 200 + int(reveal_t * 15.0)
			ctx.add_score(gain)
			ctx.sfx("coin")
			ctx.sfx("good", 1.1)
			_add_sparkles(ip, 9)
			msg = "Treasure! +%d   (%d/%d found)" % [gain, found, _treasure_count()]
			msg_t = 2.2
			_update_hud()
			if found >= _treasure_count():
				_level_done()
			elif digs <= 0:
				_out_of_digs()
			return true
		items[best] = it
		shake_t = 0.4
		ctx.sfx("bad")
		msg = "Just a %s! Dig wasted." % ("rock" if str(it.kind) == "rock" else "smelly old boot")
		msg_t = 2.2
		_update_hud()
		if digs <= 0:
			_out_of_digs()
		return false
	holes.append({"pos": p, "t": 0.0})
	ctx.sfx("hit", 0.8)
	msg = "Nothing but sand... %d digs left." % digs
	msg_t = 2.0
	_update_hud()
	if digs <= 0:
		_out_of_digs()
	return false

func _out_of_digs() -> void:
	ctx.set_hud("DIVE %d/5   FOUND %d/%d   DIGS 0" % [level, found, _treasure_count()])
	ctx.end_game(false, "OUT OF DIGS!")

func _level_done() -> void:
	var bonus := 150 + pings * 60 + digs * 50 + level * 50
	ctx.add_score(bonus)
	ctx.sfx("win")
	phase = "done"
	phase_t = 1.9
	reveal_t = reveal_max
	msg = "Dive %d cleared! Bonus +%d" % [level, bonus]
	msg_t = 1.9
	for it in items:
		var d: Dictionary = it
		if d.found:
			var ip: Vector2 = d.pos
			_add_sparkles(ip, 5)

func ping_rect() -> Rect2:
	return Rect2(36, 596, 240, 96)

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	if shake_t > 0.0:
		shake_t -= delta
	if reveal_t > 0.0:
		reveal_t = maxf(0.0, reveal_t - delta)
	if ping_wave_t >= 0.0:
		ping_wave_t += delta
		if ping_wave_t > 1.6:
			ping_wave_t = -1.0
	for b in bubbles:
		var d: Dictionary = b
		var p: Vector2 = d.pos
		p.y -= float(d.speed) * delta
		p.x += sin(time * 2.0 + p.y * 0.02) * 14.0 * delta
		if p.y < 108.0:
			p.y = 700.0
			p.x = rng.randf_range(20, 1260)
		d["pos"] = p
	var kept: Array = []
	for sp in sparkles:
		var d: Dictionary = sp
		d["t"] = float(d.t) + delta
		if float(d.t) < 0.9:
			kept.append(d)
	sparkles = kept
	if phase == "done":
		phase_t -= delta
		if phase_t <= 0.0:
			level += 1
			if level > 5:
				ctx.end_game(true, "TREASURE LEGEND OF THE DEEP!")
			else:
				_load_level()

func handle_input(event: InputEvent) -> void:
	if not is_press(event):
		return
	var p := press_pos(event)
	if ping_rect().has_point(p):
		do_ping()
		return
	dig_at(p)

func smoke_exercise() -> Dictionary:
	# ping, then dig up the first treasure and verify both registered
	var pings_before := pings
	var pinged := do_ping()
	var target := Vector2.ZERO
	for it in items:
		var d: Dictionary = it
		if is_treasure(str(d.kind)) and not d.dug:
			target = d.pos
			break
	if target == Vector2.ZERO:
		return {"ok": false}
	var before_score: int = ctx.score
	var before_found := found
	var dug_ok := dig_at(target)
	var ok: bool = pinged and pings == pings_before - 1 and dug_ok \
		and found == before_found + 1 and ctx.score > before_score
	return {"ok": ok, "found": found, "level": level, "score": ctx.score}

# --- drawing ---
func _draw_item_shape(kind: String, p: Vector2, s: float, col: Color, detail: bool) -> void:
	match kind:
		"chest":
			rr(Rect2(p + Vector2(-44, -16) * s, Vector2(88, 48) * s), col, 8)
			draw_arc(p + Vector2(0, -14) * s, 44.0 * s, PI, TAU, 24, col, 30.0 * s, true)
			if detail:
				rr(Rect2(p + Vector2(-44, -20) * s, Vector2(88, 10) * s), Color(1.0, 0.82, 0.35), 4)
				rr(Rect2(p + Vector2(-11, -26) * s, Vector2(22, 30) * s), Color(1.0, 0.82, 0.35), 5)
				circ(p + Vector2(0, -12) * s, 6.0 * s, Color(0.35, 0.22, 0.08))
		"gem":
			var pts := PackedVector2Array([p + Vector2(0, -46) * s, p + Vector2(34, -10) * s,
				p + Vector2(16, 36) * s, p + Vector2(-16, 36) * s, p + Vector2(-34, -10) * s])
			draw_colored_polygon(pts, col)
			if detail:
				draw_line(p + Vector2(-34, -10) * s, p + Vector2(34, -10) * s,
					Color(1, 1, 1, 0.75), 4.0 * s, true)
				draw_line(p + Vector2(0, -46) * s, p + Vector2(0, 36) * s,
					Color(1, 1, 1, 0.45), 3.0 * s, true)
				star(p + Vector2(-14, -26) * s, 11.0 * s, Color(1, 1, 1, 0.9))
		"coins":
			for i in range(7):
				var off := Vector2(-38.0 + float(i % 4) * 25.0, 22.0 - float(i / 4) * 20.0) * s
				circ(p + off, 17.0 * s, col)
				if detail:
					ring(p + off, 11.0 * s, Color(0.85, 0.60, 0.15), 3.0 * s)
			if detail:
				circ(p + Vector2(0, -22) * s, 17.0 * s, Color(1.0, 0.88, 0.40))
				txt("$", p.x, p.y - 12.0 * s, int(26.0 * s), Color(0.70, 0.48, 0.08), 40)
		"rock":
			var pts := PackedVector2Array([p + Vector2(-46, 30) * s, p + Vector2(-38, -14) * s,
				p + Vector2(-8, -38) * s, p + Vector2(30, -26) * s, p + Vector2(48, 12) * s,
				p + Vector2(38, 30) * s])
			draw_colored_polygon(pts, col)
			if detail:
				draw_line(p + Vector2(-20, -18) * s, p + Vector2(4, 12) * s,
					Color(0, 0, 0, 0.25), 4.0 * s, true)
		_:  # boot
			draw_colored_polygon(PackedVector2Array([p + Vector2(-18, -44) * s,
				p + Vector2(16, -44) * s, p + Vector2(16, 8) * s, p + Vector2(46, 20) * s,
				p + Vector2(46, 36) * s, p + Vector2(-18, 36) * s]), col)
			if detail:
				rr(Rect2(p + Vector2(-22, -52) * s, Vector2(42, 14) * s), col.lightened(0.25), 5)

func _item_color(kind: String) -> Color:
	match kind:
		"chest":
			return Color(0.55, 0.34, 0.16)
		"gem":
			return Color(0.35, 0.95, 0.85)
		"coins":
			return Color(1.0, 0.80, 0.28)
		"rock":
			return Color(0.45, 0.50, 0.58)
		_:
			return Color(0.40, 0.30, 0.42)

func _draw() -> void:
	grad_bg(Color(0.10, 0.48, 0.72), Color(0.02, 0.16, 0.34))
	var shake := Vector2.ZERO
	if shake_t > 0.0:
		shake = Vector2(sin(time * 50.0) * 6.0 * shake_t, 0)
	# god rays
	for i in range(6):
		var x := 120.0 + i * 210.0 + sin(time * 0.4 + i) * 18.0
		draw_colored_polygon(PackedVector2Array([Vector2(x, 92), Vector2(x + 70, 92),
			Vector2(x + 190, 560), Vector2(x + 60, 560)]), Color(1.0, 0.98, 0.80, 0.07))
	# distant wreck silhouette
	draw_colored_polygon(PackedVector2Array([Vector2(950, 470), Vector2(1180, 470),
		Vector2(1120, 540), Vector2(990, 540)]), Color(0.03, 0.12, 0.24, 0.55))
	draw_line(Vector2(1060, 470), Vector2(1060, 330), Color(0.03, 0.12, 0.24, 0.55), 12.0, true)
	draw_line(Vector2(1060, 350), Vector2(1140, 430), Color(0.03, 0.12, 0.24, 0.45), 6.0, true)
	# fish
	for i in range(7):
		var fx := fmod(float(i * 331) + time * (26.0 + i * 5.0), 1420.0) - 70.0
		var fy := 170.0 + fmod(float(i * 83), 190.0) + sin(time * 2.0 + i * 2.4) * 8.0
		var fc := Color(1.0, 0.62, 0.35, 0.85) if i % 2 == 0 else Color(0.55, 0.90, 1.0, 0.85)
		draw_colored_polygon(PackedVector2Array([Vector2(fx - 22, fy), Vector2(fx + 12, fy - 11),
			Vector2(fx + 12, fy + 11)]), fc)
		draw_colored_polygon(PackedVector2Array([Vector2(fx + 12, fy), Vector2(fx + 30, fy - 13),
			Vector2(fx + 30, fy + 13)]), fc.darkened(0.15))
		circ(Vector2(fx - 12, fy - 2), 3.5, Color(0.05, 0.10, 0.20))
	# sand seabed with dunes
	var sand := PackedVector2Array()
	for i in range(33):
		var x := float(i) * 40.0
		sand.append(Vector2(x, 512.0 + sin(x * 0.008 + 1.3) * 22.0) + shake)
	sand.append(Vector2(1280, 720))
	sand.append(Vector2(0, 720))
	draw_colored_polygon(sand, Color(0.87, 0.72, 0.45))
	var sand2 := PackedVector2Array()
	for i in range(33):
		var x := float(i) * 40.0
		sand2.append(Vector2(x, 592.0 + sin(x * 0.011 + 4.0) * 16.0) + shake)
	sand2.append(Vector2(1280, 720))
	sand2.append(Vector2(0, 720))
	draw_colored_polygon(sand2, Color(0.78, 0.62, 0.38))
	# pebbles + shells
	for i in range(40):
		var px := fmod(float(i * 197 + 53), 1240.0) + 20.0
		var py := 540.0 + fmod(float(i * 61 + 17), 150.0)
		circ(Vector2(px, py) + shake, 4.0 + fmod(float(i * 7), 5.0), Color(0.70, 0.55, 0.34, 0.8))
	# seaweed + coral
	for i in range(11):
		var wx := 60.0 + i * 118.0 + fmod(float(i * 37), 40.0)
		var sway := sin(time * 1.7 + i * 1.3) * 12.0
		for blade in range(3):
			var bx := wx + blade * 13.0 - 13.0
			draw_line(Vector2(bx, 640) + shake, Vector2(bx + sway, 520 - blade * 18) + shake,
				Color(0.16, 0.62, 0.38, 0.9), 9.0, true)
	for cx in [210.0, 640.0, 1090.0]:
		for b in range(5):
			var a := -PI * 0.5 + (float(b) - 2.0) * 0.42
			draw_line(Vector2(cx, 648) + shake,
				Vector2(cx, 648) + Vector2(cos(a), sin(a)) * 62.0 + shake,
				Color(0.98, 0.48, 0.55), 11.0, true)
			circ(Vector2(cx, 648) + Vector2(cos(a), sin(a)) * 62.0 + shake, 9, Color(1.0, 0.62, 0.68))
	# sonar wave rings from the surface buoy
	if ping_wave_t >= 0.0:
		for r in range(3):
			var rad := ping_wave_t * 620.0 - float(r) * 90.0
			if rad > 10.0:
				var a: float = clampf(0.75 - ping_wave_t * 0.45, 0.0, 0.75)
				draw_arc(Vector2(640, 120), rad, 0.15 * PI, 0.85 * PI, 64,
					Color(0.45, 1.0, 0.95, a), 6.0, true)
	# buoy / sonar dome
	circ(Vector2(640, 118), 30, Color(0.98, 0.55, 0.25))
	rr(Rect2(598, 104, 84, 16), Color(1, 1, 1, 0.9), 8)
	circ(Vector2(640, 142), 13, Color(0.45, 1.0, 0.95) if reveal_t > 0.0 else Color(0.30, 0.55, 0.65))
	# buried mounds (always faintly visible), silhouettes while revealed
	var reveal_a := clampf(reveal_t / 1.1, 0.0, 1.0)
	for it in items:
		var d: Dictionary = it
		var p: Vector2 = d.pos
		p += shake
		if d.dug:
			_draw_item_shape(str(d.kind), p + Vector2(0, -6), 1.0, _item_color(str(d.kind)), true)
			if d.found:
				star(p + Vector2(38, -52), 13.0 + sin(time * 5.0) * 3.0, Color(1.0, 0.92, 0.45))
		else:
			# sand mound hint
			draw_arc(p + Vector2(0, 26), 52.0, PI, TAU, 28, Color(0.72, 0.56, 0.32, 0.85), 12.0, true)
			if reveal_a > 0.02:
				var sil := Color(0.04, 0.14, 0.26, 0.88 * reveal_a)
				_draw_item_shape(str(d.kind), p, 1.0, sil, false)
				ring(p, 62.0, Color(0.45, 1.0, 0.95, 0.55 * reveal_a), 3.5)
	# empty dig holes
	for h in holes:
		var d: Dictionary = h
		var p: Vector2 = d.pos
		draw_arc(p + Vector2(0, 8), 34.0, 0, PI, 24, Color(0.55, 0.42, 0.24), 14.0, true)
		txt("x", p.x, p.y + 2, 30, Color(0.50, 0.38, 0.20), 40)
	# bubbles
	for b in bubbles:
		var d: Dictionary = b
		var p: Vector2 = d.pos
		ring(p, float(d.r), Color(1, 1, 1, 0.45), 2.0)
		circ(p + Vector2(-float(d.r) * 0.35, -float(d.r) * 0.35), float(d.r) * 0.28, Color(1, 1, 1, 0.7))
	# sparkles
	for sp in sparkles:
		var d: Dictionary = sp
		var a: float = 1.0 - float(d.t) / 0.9
		var p: Vector2 = d.pos
		star(p + Vector2(0, -float(d.t) * 46.0), 14.0 * a + 4.0, Color(1.0, 0.90, 0.45, a))
	# reveal countdown bar
	if reveal_t > 0.0:
		var frac := clampf(reveal_t / reveal_max, 0.0, 1.0)
		rr(Rect2(440, 104, 400, 22), Color(0, 0, 0, 0.35), 11)
		rr(Rect2(444, 108, 392.0 * frac, 14), Color(0.45, 1.0, 0.95), 7)
	# message pill
	if msg_t > 0.0 and msg != "":
		rr(Rect2(340, 140, 600, 52), Color(0.02, 0.14, 0.28, 0.90), 18)
		txt(msg, 640, 176, 27, Color.WHITE, 590)
	else:
		rr(Rect2(340, 140, 600, 52), Color(0.02, 0.14, 0.28, 0.55), 18)
		txt("PING to reveal, tap sand to dig", 640, 176, 27, Color(0.85, 0.97, 1.0), 590)
	# PING button
	var pr := ping_rect()
	var can_ping := pings > 0 and phase == "play"
	rr(pr, Color(0.10, 0.75, 0.72) if can_ping else Color(0.25, 0.38, 0.45), 24)
	rr_outline(pr, Color(1, 1, 1, 0.75), 24, 3)
	for r in range(3):
		draw_arc(pr.get_center() + Vector2(-78, 0), 12.0 + r * 13.0 + sin(time * 4.0) * 2.0,
			-0.7, 0.7, 20, Color.WHITE, 5.0, true)
	txt("PING x%d" % pings, pr.get_center().x + 34, pr.get_center().y + 15, 40, Color.WHITE, 190)
	# digs indicator (shovels as pips)
	rr(Rect2(1004, 596, 240, 96), Color(0.02, 0.14, 0.28, 0.72), 24)
	txt("DIGS", 1124, 634, 28, Color(1.0, 0.88, 0.60), 220)
	for i in range(maxi(digs, 0)):
		var px := 1040.0 + float(i) * 34.0
		draw_line(Vector2(px, 648), Vector2(px + 10, 674), Color(0.80, 0.60, 0.35), 6.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(px + 2, 668), Vector2(px + 20, 668),
			Vector2(px + 11, 686)]), Color(0.85, 0.88, 0.92))
	if phase == "done":
		txt("ALL TREASURE FOUND!", 640, 300, 52, Color(1.0, 0.88, 0.40), 900)

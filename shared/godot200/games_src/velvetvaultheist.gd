extends "res://scripts/game_base.gd"
## Velvet Vault Heist — drag to sneak a thief past sweeping camera cones.
## Moving inside a cone (outside shadow) fills the alert meter; freeze or
## hide in shadow to stay unseen. Reach the vault on 10 floors.

var floor_no: int = 1
var lives: int = 3
var gems_got: int = 0
var thief: Vector2 = Vector2.ZERO
var target: Vector2 = Vector2.ZERO
var dragging: bool = false
var moving: bool = false
var facing: float = 1.0
var alert: float = 0.0
var in_cone: bool = false
var in_shadow: bool = false
var invuln: float = 0.0
var flash_t: float = 0.0
var banner_t: float = 0.0
var banner_text: String = ""
var cameras: Array = []   # {pos, base, amp, speed, phase, range}
var shadows: Array = []   # Rect2
var gems: Array = []      # {pos, got, phase}
var dust: Array = []      # {pos, phase} ambient motes

const THIEF_SPEED := 345.0
const CONE_HALF := 0.40

func meta() -> Dictionary:
	return {"title": "Velvet Vault Heist", "tagline": "Freeze in the light. Slip through the dark.",
		"howto": ["Drag to sneak toward the vault door.",
			"Cameras catch you only while you MOVE in their cone.",
			"Release to freeze, or hide in dark shadow patches.",
			"Grab gems, crack all 10 floors, keep your 3 lives."],
		"bg": Color(0.16, 0.05, 0.14), "accent": Color(0.91, 0.25, 0.36), "accent2": Color(1.0, 0.80, 0.35)}

func floor_rect() -> Rect2:
	return Rect2(36.0, top_pad + 22.0, W - 72.0, H - top_pad - 62.0)

func start_pos() -> Vector2:
	var fr := floor_rect()
	return Vector2(fr.position.x + 74.0, fr.get_center().y)

func vault_center() -> Vector2:
	var fr := floor_rect()
	return Vector2(fr.position.x + fr.size.x - 62.0, fr.get_center().y)

func start_game() -> void:
	floor_no = 1
	lives = 3
	gems_got = 0
	dust.clear()
	for i in range(36):
		dust.append({"pos": Vector2(rng.randf_range(40, W - 40), rng.randf_range(top_pad + 30, H - 50)),
			"phase": rng.randf_range(0, TAU)})
	_load_floor()

func _load_floor() -> void:
	var fr := floor_rect()
	thief = start_pos()
	target = thief
	dragging = false
	moving = false
	alert = 0.0
	invuln = 0.8
	flash_t = 0.0
	banner_t = 0.0
	var lrng := RandomNumberGenerator.new()
	lrng.seed = 7100 + floor_no * 977
	# cameras: 3 on floor 1, +1 every two floors, faster sweeps each floor
	cameras.clear()
	var cam_count := mini(3 + (floor_no - 1) / 2, 7)
	for i in range(cam_count):
		var fx := 270.0 + (W - 540.0) * (float(i) + 0.5) / float(cam_count)
		var on_top := i % 2 == 0
		var cy := fr.position.y + 8.0 if on_top else fr.position.y + fr.size.y - 8.0
		var dir_sign := 1.0 if i % 4 < 2 else -1.0
		cameras.append({
			"pos": Vector2(fx + lrng.randf_range(-36, 36), cy),
			"base": PI * 0.5 if on_top else -PI * 0.5,
			"amp": lrng.randf_range(0.72, 0.92),
			"speed": dir_sign * (0.52 + float(floor_no) * 0.075 + float(i) * 0.045),
			"phase": lrng.randf_range(0, TAU),
			"range": 420.0 + float(floor_no) * 6.0})
	# shadow patches: more every floor, spread in x bands
	shadows.clear()
	var shadow_count := mini(3 + floor_no, 9)
	for i in range(shadow_count):
		var band_x := fr.position.x + 190.0 + (fr.size.x - 430.0) * float(i) / float(maxi(shadow_count - 1, 1))
		var sw := lrng.randf_range(150, 235)
		var sh := lrng.randf_range(105, 175)
		var sx := clampf(band_x + lrng.randf_range(-55, 55) - sw * 0.5, fr.position.x + 130.0, fr.position.x + fr.size.x - 250.0 - sw)
		var sy := lrng.randf_range(fr.position.y + 26.0, fr.position.y + fr.size.y - 26.0 - sh)
		shadows.append(Rect2(sx, sy, sw, sh))
	# bonus gems
	gems.clear()
	var gem_count := 3 + floor_no / 3
	for i in range(gem_count):
		var gx := lrng.randf_range(fr.position.x + 230.0, fr.position.x + fr.size.x - 260.0)
		var gy := lrng.randf_range(fr.position.y + 70.0, fr.position.y + fr.size.y - 70.0)
		gems.append({"pos": Vector2(gx, gy), "got": false, "phase": lrng.randf_range(0, TAU)})
	ctx.set_hud("FLOOR %d/10   LIVES %d   GEMS %d" % [floor_no, lives, gems_got])

func cam_angle(cam: Dictionary) -> float:
	return cam.base + sin(time * cam.speed + cam.phase) * cam.amp

func _point_in_cone(p: Vector2) -> bool:
	for cam in cameras:
		var to_p: Vector2 = p - cam.pos
		if to_p.length() <= cam.range:
			if absf(angle_difference(cam_angle(cam), to_p.angle())) <= CONE_HALF:
				return true
	return false

func _point_in_shadow(p: Vector2) -> bool:
	for r in shadows:
		if (r as Rect2).grow(6.0).has_point(p):
			return true
	return false

func _caught() -> void:
	lives -= 1
	alert = 0.0
	flash_t = 0.55
	ctx.sfx("hurt")
	if lives <= 0:
		ctx.set_hud("FLOOR %d/10   LIVES 0   GEMS %d" % [floor_no, gems_got])
		ctx.end_game(false, "CAUGHT ON FLOOR %d" % floor_no)
		return
	thief = start_pos()
	target = thief
	dragging = false
	invuln = 1.4
	banner_text = "SPOTTED! BACK TO THE DOOR"
	banner_t = 1.1

func _floor_complete() -> void:
	var bonus := 200 + floor_no * 60 + lives * 40
	ctx.add_score(bonus)
	ctx.sfx("win")
	if floor_no >= 10:
		ctx.end_game(true, "THE VELVET VAULT IS YOURS!")
		return
	banner_text = "FLOOR %d CRACKED  +%d" % [floor_no, bonus]
	banner_t = 1.5
	floor_no += 1
	dragging = false

func process_game(delta: float) -> void:
	super.process_game(delta)
	flash_t = maxf(0.0, flash_t - delta)
	invuln = maxf(0.0, invuln - delta)
	if banner_t > 0.0:
		banner_t -= delta
		if banner_t <= 0.0 and banner_text.begins_with("FLOOR"):
			_load_floor()
		ctx.set_hud("FLOOR %d/10   LIVES %d   GEMS %d" % [floor_no, lives, gems_got])
		return
	# movement: thief walks toward the held drag point; release = freeze
	var before := thief
	if dragging:
		var to_t := target - thief
		var step := THIEF_SPEED * delta
		if to_t.length() > 4.0:
			thief += to_t.normalized() * minf(step, to_t.length())
			if absf(to_t.x) > 6.0:
				facing = 1.0 if to_t.x > 0.0 else -1.0
	var fr := floor_rect()
	thief.x = clampf(thief.x, fr.position.x + 34.0, fr.position.x + fr.size.x - 30.0)
	thief.y = clampf(thief.y, fr.position.y + 40.0, fr.position.y + fr.size.y - 36.0)
	moving = thief.distance_to(before) > 1.6
	in_shadow = _point_in_shadow(thief)
	in_cone = _point_in_cone(thief)
	# detection: only moving, lit, and exposed fills the alert meter
	if moving and in_cone and not in_shadow and invuln <= 0.0:
		alert += delta / 0.5
		if alert >= 1.0:
			_caught()
			return
	else:
		alert = maxf(0.0, alert - delta * 1.6)
	# gems
	for g in gems:
		if not g.got and thief.distance_to(g.pos) < 48.0:
			g.got = true
			gems_got += 1
			ctx.add_score(50)
			ctx.sfx("coin", rng.randf_range(0.95, 1.2))
	# vault reached?
	var vc := vault_center()
	if thief.x > vc.x - 58.0 and absf(thief.y - vc.y) < 128.0:
		_floor_complete()
	ctx.set_hud("FLOOR %d/10   LIVES %d   GEMS %d" % [floor_no, lives, gems_got])

func handle_input(event: InputEvent) -> void:
	if is_press(event) or event is InputEventScreenDrag:
		var fr := floor_rect()
		var p := press_pos(event)
		target = Vector2(clampf(p.x, fr.position.x + 30.0, fr.position.x + fr.size.x - 26.0),
			clampf(p.y, fr.position.y + 36.0, fr.position.y + fr.size.y - 32.0))
		dragging = true
	elif is_release(event):
		dragging = false
		target = thief

func smoke_exercise() -> Dictionary:
	if cameras.is_empty():
		start_game()
	banner_t = 0.0
	invuln = 0.0
	# 1) gem pickup scores
	gems.append({"pos": thief, "got": false, "phase": 0.0})
	var before: int = ctx.score
	process_game(0.016)
	var scored: bool = ctx.score > before
	# 2) moving inside a cone (no shadow cover) raises the alert meter
	shadows.clear()
	var cam: Dictionary = cameras[0]
	var ang := cam_angle(cam)
	thief = cam.pos + Vector2(cos(ang), sin(ang)) * 170.0
	var fr := floor_rect()
	thief.x = clampf(thief.x, fr.position.x + 40.0, fr.position.x + fr.size.x - 160.0)
	thief.y = clampf(thief.y, fr.position.y + 46.0, fr.position.y + fr.size.y - 46.0)
	target = thief + Vector2(260.0, 0.0)
	dragging = true
	alert = 0.0
	process_game(0.016)
	var detected: bool = alert > 0.0 or lives < 3
	# 3) freezing in the cone is safe: alert must decay, no life lost
	var lives_now := lives
	dragging = false
	target = thief
	process_game(0.05)
	var freeze_safe: bool = lives == lives_now
	return {"ok": scored and detected and freeze_safe, "score_before": before,
		"score_after": ctx.score, "alert": alert, "lives": lives}

func _draw() -> void:
	grad_bg(Color(0.20, 0.06, 0.17), Color(0.09, 0.03, 0.12))
	var fr := floor_rect()
	# marble checker floor
	var tile := 82.0
	var cols := int(ceil(fr.size.x / tile))
	var rows := int(ceil(fr.size.y / tile))
	for r in range(rows):
		for c in range(cols):
			var rect := Rect2(fr.position + Vector2(c * tile, r * tile), Vector2(tile, tile)).intersection(fr)
			var col := Color(0.30, 0.16, 0.34) if (r + c) % 2 == 0 else Color(0.24, 0.12, 0.28)
			draw_rect(rect, col)
	# velvet carpet down the middle
	var mid_y := fr.get_center().y
	draw_rect(Rect2(fr.position.x, mid_y - 58.0, fr.size.x, 116.0), Color(0.52, 0.10, 0.20))
	draw_rect(Rect2(fr.position.x, mid_y - 58.0, fr.size.x, 7.0), Color(0.85, 0.62, 0.25))
	draw_rect(Rect2(fr.position.x, mid_y + 51.0, fr.size.x, 7.0), Color(0.85, 0.62, 0.25))
	# entry door (start)
	var sp := start_pos()
	rr(Rect2(fr.position.x + 6.0, mid_y - 92.0, 54.0, 184.0), Color(0.16, 0.10, 0.22), 10)
	rr_outline(Rect2(fr.position.x + 6.0, mid_y - 92.0, 54.0, 184.0), Color(0.85, 0.62, 0.25), 10, 3)
	txt("IN", fr.position.x + 33.0, mid_y + 8.0, 26, Color(1, 1, 1, 0.75), 60)
	# shadow patches
	for r in shadows:
		var rect: Rect2 = r
		rr(rect, Color(0.02, 0.02, 0.07, 0.78), 22)
		rr_outline(rect, Color(0.45, 0.55, 0.95, 0.35), 22, 3)
		txt("SHADOW", rect.get_center().x, rect.position.y + 30.0, 20, Color(0.65, 0.75, 1.0, 0.55), rect.size.x)
	# camera cones (under actors, over floor)
	for cam in cameras:
		var ang := cam_angle(cam)
		var danger: bool = in_cone and moving and not in_shadow
		var cone_col := Color(1.0, 0.30, 0.25, 0.30) if danger else Color(1.0, 0.85, 0.35, 0.20)
		var pts := PackedVector2Array()
		pts.append(cam.pos)
		var segs := 18
		for k in range(segs + 1):
			var a := ang - CONE_HALF + 2.0 * CONE_HALF * float(k) / float(segs)
			pts.append(cam.pos + Vector2(cos(a), sin(a)) * cam.range)
		draw_colored_polygon(pts, cone_col)
		draw_arc(cam.pos, cam.range, ang - CONE_HALF, ang + CONE_HALF, 24,
			Color(cone_col, 0.55), 3.0, true)
	# gems
	for g in gems:
		if g.got:
			continue
		var p: Vector2 = g.pos + Vector2(0, sin(time * 3.2 + g.phase) * 6.0)
		circ(p, 30.0, Color(0.35, 0.95, 0.85, 0.18))
		var gem_pts := PackedVector2Array([p + Vector2(0, -24), p + Vector2(17, -6),
			p + Vector2(0, 26), p + Vector2(-17, -6)])
		draw_colored_polygon(gem_pts, Color(0.30, 0.95, 0.82))
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -24), p + Vector2(17, -6),
			p + Vector2(-17, -6)]), Color(0.75, 1.0, 0.95))
		star(p + Vector2(14, -18), 9.0 + 3.0 * sin(time * 5.0 + g.phase), Color(1, 1, 1, 0.9))
	# vault door
	var vc := vault_center()
	var pulse := 0.5 + 0.5 * sin(time * 2.6)
	circ(vc, 138.0 + pulse * 10.0, Color(1.0, 0.80, 0.35, 0.10 + pulse * 0.06))
	rr(Rect2(vc.x - 56.0, vc.y - 118.0, 112.0, 236.0), Color(0.32, 0.34, 0.42), 16)
	rr(Rect2(vc.x - 44.0, vc.y - 106.0, 88.0, 212.0), Color(0.45, 0.48, 0.58), 12)
	rr_outline(Rect2(vc.x - 44.0, vc.y - 106.0, 88.0, 212.0), Color(1.0, 0.80, 0.35), 12, 4)
	ring(vc, 38.0, Color(0.85, 0.62, 0.25), 9.0)
	for k in range(4):
		var a := time * 0.5 + float(k) * PI * 0.5
		draw_line(vc, vc + Vector2(cos(a), sin(a)) * 38.0, Color(0.85, 0.62, 0.25), 8.0, true)
	circ(vc, 11.0, Color(0.55, 0.40, 0.16))
	txt("VAULT", vc.x, vc.y - 132.0, 30, Color(1.0, 0.85, 0.40), 140)
	# cameras (mounts + lens)
	for cam in cameras:
		var ang := cam_angle(cam)
		var dir := Vector2(cos(ang), sin(ang))
		rr(Rect2(cam.pos.x - 26.0, cam.pos.y - 15.0, 52.0, 30.0), Color(0.14, 0.14, 0.20), 8)
		circ(cam.pos + dir * 22.0, 15.0, Color(0.22, 0.22, 0.30))
		var lens_col := Color(1.0, 0.25, 0.25) if int(time * 2.0) % 2 == 0 else Color(0.65, 0.12, 0.16)
		circ(cam.pos + dir * 26.0, 8.0, lens_col)
	# ambient dust motes
	for d in dust:
		var p: Vector2 = d.pos + Vector2(sin(time * 0.7 + d.phase) * 14.0, cos(time * 0.5 + d.phase) * 10.0)
		circ(p, 2.6, Color(1, 0.9, 0.7, 0.35))
	# drag target marker
	if dragging and thief.distance_to(target) > 30.0:
		ring(target, 17.0 + 4.0 * sin(time * 6.0), Color(1, 1, 1, 0.55), 3.0)
		circ(target, 4.0, Color(1, 1, 1, 0.7))
	_draw_thief()
	# wall frame
	rr_outline(fr, Color(0.85, 0.62, 0.25, 0.85), 14, 5)
	# alert meter + status
	if alert > 0.01:
		var bw := 300.0
		rr(Rect2(W * 0.5 - bw * 0.5, top_pad + 30.0, bw, 22.0), Color(0, 0, 0, 0.55), 11)
		rr(Rect2(W * 0.5 - bw * 0.5, top_pad + 30.0, bw * clampf(alert, 0.0, 1.0), 22.0),
			Color(1.0, 0.30, 0.25), 11)
		txt("FREEZE!", W * 0.5, top_pad + 80.0, 34, Color(1.0, 0.45, 0.40))
	elif in_shadow:
		txt("HIDDEN IN SHADOW", W * 0.5, top_pad + 56.0, 28, Color(0.65, 0.80, 1.0, 0.9))
	elif in_cone and not moving:
		txt("FROZEN - SAFE", W * 0.5, top_pad + 56.0, 28, Color(1.0, 0.90, 0.55, 0.95))
	if banner_t > 0.0:
		rr(Rect2(W * 0.5 - 330.0, H * 0.5 - 52.0, 660.0, 104.0), Color(0.05, 0.02, 0.10, 0.82), 24)
		rr_outline(Rect2(W * 0.5 - 330.0, H * 0.5 - 52.0, 660.0, 104.0), Color(1.0, 0.80, 0.35), 24, 4)
		txt(banner_text, W * 0.5, H * 0.5 + 14.0, 42, Color(1.0, 0.88, 0.50), 640)
	if flash_t > 0.0:
		draw_rect(Rect2(0, 0, W, H), Color(1.0, 0.15, 0.15, flash_t * 0.45))
	txt("Drag to sneak - release to freeze in the light", W * 0.5, H - 8.0, 24, Color(1, 1, 1, 0.55))

func _draw_thief() -> void:
	var bob := sin(time * 11.0) * 3.0 if moving else sin(time * 2.4) * 1.5
	var p := thief + Vector2(0, bob)
	var blink := invuln > 0.0 and int(time * 10.0) % 2 == 0
	var alpha := 0.45 if blink else 1.0
	if in_shadow:
		alpha *= 0.72
	# ground shadow
	circ(thief + Vector2(0, 34.0), 30.0, Color(0, 0, 0, 0.35))
	# loot sack behind
	var sack := p + Vector2(-facing * 30.0, 8.0)
	circ(sack, 21.0, Color(0.62, 0.48, 0.30, alpha))
	circ(sack + Vector2(-facing * 4.0, -16.0), 9.0, Color(0.72, 0.57, 0.37, alpha))
	txt("$", sack.x, sack.y + 8.0, 24, Color(0.35, 0.25, 0.12, alpha), 40)
	# legs
	var stride := sin(time * 11.0) * 13.0 if moving else 0.0
	draw_line(p + Vector2(-8, 22), p + Vector2(-8 + stride, 40), Color(0.10, 0.10, 0.16, alpha), 11.0, true)
	draw_line(p + Vector2(8, 22), p + Vector2(8 - stride, 40), Color(0.10, 0.10, 0.16, alpha), 11.0, true)
	# body (striped burglar shirt)
	rr(Rect2(p.x - 23.0, p.y - 14.0, 46.0, 42.0), Color(0.16, 0.16, 0.24, alpha), 15)
	for i in range(3):
		draw_rect(Rect2(p.x - 23.0, p.y - 4.0 + float(i) * 13.0, 46.0, 6.0), Color(0.85, 0.85, 0.90, alpha * 0.85))
	# head + mask + beanie
	circ(p + Vector2(0, -34.0), 21.0, Color(0.96, 0.76, 0.58, alpha))
	draw_arc(p + Vector2(0, -38.0), 21.0, PI, TAU, 20, Color(0.10, 0.10, 0.16, alpha), 13.0, true)
	rr(Rect2(p.x - 21.0, p.y - 42.0, 42.0, 13.0), Color(0.08, 0.08, 0.12, alpha), 6)
	circ(p + Vector2(-8.0 + facing * 3.0, -35.0), 3.6, Color(1, 1, 1, alpha))
	circ(p + Vector2(8.0 + facing * 3.0, -35.0), 3.6, Color(1, 1, 1, alpha))
	# status icon
	if alert > 0.01:
		txt("!", p.x, p.y - 72.0, 48, Color(1.0, 0.35, 0.30), 60)
	elif in_cone and not in_shadow:
		txt("...", p.x, p.y - 66.0, 34, Color(1.0, 0.90, 0.55, 0.9), 80)

extends "res://scripts/game_base.gd"
## Emberkeep Defense — mini tower defense, 3 tower types, 10 waves.

const COLS := 13
const ROWS := 6
# path cells (col,row) S-curve
const PATH := [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1),
	Vector2i(5, 1), Vector2i(6, 1), Vector2i(6, 2), Vector2i(6, 3), Vector2i(5, 3), Vector2i(4, 3),
	Vector2i(3, 3), Vector2i(2, 3), Vector2i(2, 4), Vector2i(2, 5), Vector2i(3, 5), Vector2i(4, 5),
	Vector2i(5, 5), Vector2i(6, 5), Vector2i(7, 5), Vector2i(8, 5), Vector2i(9, 5), Vector2i(10, 5),
	Vector2i(11, 5), Vector2i(12, 5)]
const TOWERS := [
	{"name": "ARROW", "cost": 50, "range": 215.0, "dmg": 16.0, "rate": 0.42, "color": Color(0.95, 0.78, 0.35)},
	{"name": "FROST", "cost": 75, "range": 190.0, "dmg": 7.0, "rate": 0.65, "color": Color(0.45, 0.85, 1.0)},
	{"name": "CANNON", "cost": 120, "range": 245.0, "dmg": 46.0, "rate": 1.45, "color": Color(1.0, 0.50, 0.28)},
]

var gold: int = 220
var keep_hp: int = 20
var wave: int = 0
var wave_active: bool = false
var to_spawn: int = 0
var spawn_t: float = 0.0
var towers: Array = []    # {cell, type, cool}
var enemies: Array = []   # {pos, hp, max_hp, speed, seg, slow_t, slow_f}
var shots: Array = []     # {pos, target(ref dict), type, speed}
var selected: int = 0
var path_set: Dictionary = {}

func meta() -> Dictionary:
	return {"title": "Emberkeep Defense", "tagline": "Hold the keep. Spend wisely.",
		"howto": ["Tap a tower card, then tap a grass tile to build.",
			"Arrow is fast, Frost slows, Cannon splashes.",
			"Tap NEXT WAVE when ready. Kills earn gold.",
			"Do not let foes reach the keep - 20 hits and it falls."],
		"bg": Color(0.12, 0.14, 0.11), "accent": Color(1.0, 0.55, 0.24), "accent2": Color(0.59, 0.86, 0.47)}

func cell_size() -> float:
	return minf((W - 40.0) / COLS, (H - top_pad - 150.0) / ROWS)

func origin() -> Vector2:
	var cs := cell_size()
	return Vector2((W - cs * COLS) * 0.5, top_pad + 16.0)

func cell_center(cell: Vector2i) -> Vector2:
	var cs := cell_size()
	return origin() + Vector2((cell.x + 0.5) * cs, (cell.y + 0.5) * cs)

func start_game() -> void:
	gold = 220
	keep_hp = 20
	wave = 0
	wave_active = false
	towers.clear()
	enemies.clear()
	shots.clear()
	selected = 0
	path_set.clear()
	for cell in PATH:
		path_set[cell] = true
	ctx.set_hud("GOLD 220   KEEP 20")

func _hud() -> void:
	ctx.set_hud("GOLD %d   KEEP %d   WAVE %d/10" % [gold, keep_hp, maxi(wave, 1)])

func start_wave() -> void:
	if wave_active or wave >= 10:
		return
	wave += 1
	to_spawn = 6 + wave * 3
	spawn_t = 0.0
	wave_active = true
	ctx.sfx("power")
	_hud()

func place_tower(cell: Vector2i, type: int) -> bool:
	if path_set.has(cell):
		return false
	for t in towers:
		if t.cell == cell:
			return false
	var cost: int = TOWERS[type].cost
	if gold < cost:
		ctx.sfx("bad")
		return false
	gold -= cost
	towers.append({"cell": cell, "type": type, "cool": 0.0})
	ctx.sfx("good")
	_hud()
	return true

func _spawn_enemy() -> void:
	var hp := 42.0 * pow(1.30, wave - 1) * rng.randf_range(0.9, 1.15)
	enemies.append({"pos": cell_center(PATH[0]) + Vector2(-70, 0), "hp": hp, "max_hp": hp,
		"speed": rng.randf_range(52, 66) + wave * 3.5, "seg": 0, "slow_t": 0.0,
		"boss": to_spawn == 1 and wave % 5 == 0})

func process_game(delta: float) -> void:
	super.process_game(delta)
	if wave_active and to_spawn > 0:
		spawn_t -= delta
		if spawn_t <= 0.0:
			spawn_t = clampf(1.15 - wave * 0.07, 0.45, 1.15)
			to_spawn -= 1
			_spawn_enemy()
	# enemies along path
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		e.slow_t = maxf(0.0, e.slow_t - delta)
		var sp: float = e.speed * (0.45 if e.slow_t > 0.0 else 1.0)
		var target: Vector2 = cell_center(PATH[mini(e.seg, PATH.size() - 1)])
		if e.seg >= PATH.size():
			target = cell_center(PATH[PATH.size() - 1]) + Vector2(90, 0)
		var to_t: Vector2 = target - e.pos
		if to_t.length() < 6.0:
			e.seg += 1
			if e.seg > PATH.size():
				enemies.remove_at(i)
				keep_hp -= 3 if e.boss else 1
				ctx.sfx("hurt")
				_hud()
				if keep_hp <= 0:
					ctx.end_game(false, "THE KEEP HAS FALLEN")
					return
				continue
		else:
			e.pos += to_t.normalized() * sp * delta
	# towers fire
	for t in towers:
		t.cool -= delta
		if t.cool > 0.0:
			continue
		var spec: Dictionary = TOWERS[t.type]
		var tp := cell_center(t.cell)
		var best: Dictionary = {}
		var best_seg := -1
		for e in enemies:
			if tp.distance_to(e.pos) <= spec.range and e.seg > best_seg:
				best = e
				best_seg = e.seg
		if not best.is_empty():
			t.cool = spec.rate
			shots.append({"pos": tp + Vector2(0, -26), "target": best, "type": t.type, "speed": 560.0})
			ctx.sfx("tap", 1.3 if t.type == 0 else 0.8)
	# shots
	for i in range(shots.size() - 1, -1, -1):
		var s: Dictionary = shots[i]
		var tgt: Dictionary = s.target
		if tgt.is_empty() or tgt.hp <= 0.0 or not enemies.has(tgt):
			shots.remove_at(i)
			continue
		var to_t: Vector2 = tgt.pos - s.pos
		if to_t.length() < 26.0:
			shots.remove_at(i)
			var spec: Dictionary = TOWERS[s.type]
			if s.type == 2:  # cannon splash
				for e in enemies:
					if e.pos.distance_to(tgt.pos) < 92.0:
						e.hp -= spec.dmg
				ctx.sfx("hit")
			else:
				tgt.hp -= spec.dmg
				if s.type == 1:
					tgt.slow_t = 1.6
			continue
		s.pos += to_t.normalized() * s.speed * delta
	# deaths
	for i in range(enemies.size() - 1, -1, -1):
		if enemies[i].hp <= 0.0:
			var reward: int = 26 if enemies[i].boss else 11 + wave
			gold += reward
			ctx.add_score(reward * 2)
			ctx.sfx("coin", 1.2)
			enemies.remove_at(i)
			_hud()
	if wave_active and to_spawn <= 0 and enemies.is_empty():
		wave_active = false
		gold += 40 + wave * 8
		ctx.add_score(120)
		ctx.sfx("win")
		_hud()
		if wave >= 10:
			ctx.end_game(true, "EMBERKEEP STANDS!")

func handle_input(event: InputEvent) -> void:
	if not is_press(event):
		return
	var p := press_pos(event)
	# bottom cards
	var card_y := H - 118.0
	for i in range(3):
		var rect := Rect2(30 + i * 252, card_y, 232, 96)
		if rect.has_point(p):
			selected = i
			ctx.sfx("ui")
			return
	var wave_rect := Rect2(W - 300, card_y, 270, 96)
	if wave_rect.has_point(p):
		start_wave()
		return
	var cs := cell_size()
	var o := origin()
	var c := int(floor((p.x - o.x) / cs))
	var r := int(floor((p.y - o.y) / cs))
	if c >= 0 and c < COLS and r >= 0 and r < ROWS:
		place_tower(Vector2i(c, r), selected)

func smoke_exercise() -> Dictionary:
	var placed := place_tower(Vector2i(5, 2), 0)
	start_wave()
	for i in range(900):
		process_game(1.0 / 30.0)
		if ctx.score > 0 or gold != 220 - 50:
			break
	return {"ok": placed and wave == 1, "gold": gold, "score": ctx.score, "enemies": enemies.size()}

func _draw() -> void:
	grad_bg(Color(0.16, 0.24, 0.14), Color(0.10, 0.16, 0.10))
	var cs := cell_size()
	var o := origin()
	for r in range(ROWS):
		for c in range(COLS):
			var rect := Rect2(o + Vector2(c * cs + 2, r * cs + 2), Vector2(cs - 4, cs - 4))
			if path_set.has(Vector2i(c, r)):
				rr(rect, Color(0.62, 0.50, 0.34), 10)
			else:
				rr(rect, Color(0.22, 0.40, 0.20) if (r + c) % 2 == 0 else Color(0.20, 0.37, 0.18), 10)
	# keep at path end
	var kp := cell_center(PATH[PATH.size() - 1]) + Vector2(cs * 0.2, 0)
	rr(Rect2(kp.x - 34, kp.y - 62, 68, 104), Color(0.55, 0.57, 0.64), 8)
	for k in range(3):
		rr(Rect2(kp.x - 34 + k * 24, kp.y - 80, 16, 22), Color(0.62, 0.64, 0.71), 4)
	draw_colored_polygon(PackedVector2Array([kp + Vector2(0, -108), kp + Vector2(38, -96),
		kp + Vector2(0, -84)]), Color(1.0, 0.55, 0.24))
	rr(Rect2(kp.x - 13, kp.y + 2, 26, 40), Color(0.30, 0.22, 0.16), 8)
	# towers
	for t in towers:
		var tp := cell_center(t.cell)
		var spec: Dictionary = TOWERS[t.type]
		rr(Rect2(tp.x - 27, tp.y - 34, 54, 66), Color(0.48, 0.50, 0.57), 8)
		rr(Rect2(tp.x - 33, tp.y - 48, 66, 20), spec.color, 8)
		circ(tp + Vector2(0, -58), 15, spec.color)
		if t.type == 1:
			draw_colored_polygon(PackedVector2Array([tp + Vector2(0, -92), tp + Vector2(13, -58),
				tp + Vector2(-13, -58)]), Color(0.75, 0.94, 1.0))
		elif t.type == 2:
			rr(Rect2(tp.x - 8, tp.y - 84, 34, 17), Color(0.22, 0.22, 0.26), 6)
		else:
			draw_line(tp + Vector2(0, -78), tp + Vector2(0, -44), Color(0.85, 0.70, 0.40), 5.0, true)
	# enemies
	for e in enemies:
		var r := 30.0 if e.boss else 22.0
		var col := Color(0.72, 0.22, 0.30) if e.boss else Color(0.85, 0.38, 0.30)
		if e.slow_t > 0.0:
			col = Color(0.55, 0.80, 0.95)
		circ(e.pos, r, col)
		circ(e.pos + Vector2(-r * 0.36, -r * 0.2), r * 0.17, Color.WHITE)
		circ(e.pos + Vector2(r * 0.36, -r * 0.2), r * 0.17, Color.WHITE)
		circ(e.pos + Vector2(-r * 0.36, -r * 0.2), r * 0.08, Color(0.1, 0.05, 0.05))
		circ(e.pos + Vector2(r * 0.36, -r * 0.2), r * 0.08, Color(0.1, 0.05, 0.05))
		# hp bar
		var frac := clampf(e.hp / e.max_hp, 0.0, 1.0)
		rr(Rect2(e.pos.x - r, e.pos.y - r - 17, r * 2, 8), Color(0, 0, 0, 0.5), 4)
		rr(Rect2(e.pos.x - r, e.pos.y - r - 17, r * 2 * frac, 8), Color(0.45, 0.95, 0.45), 4)
	# shots
	for s in shots:
		circ(s.pos, 9 if s.type == 2 else 6, TOWERS[s.type].color)
	# bottom cards
	var card_y := H - 118.0
	for i in range(3):
		var spec: Dictionary = TOWERS[i]
		var rect := Rect2(30 + i * 252, card_y, 232, 96)
		var afford: bool = gold >= spec.cost
		rr(rect, Color(0.13, 0.16, 0.12, 0.92), 16)
		if selected == i:
			rr_outline(rect, spec.color, 16, 4)
		circ(rect.position + Vector2(42, 48), 24, spec.color if afford else Color(0.4, 0.4, 0.4))
		txt_left(spec.name, rect.position.x + 80, rect.position.y + 44, 32,
			Color.WHITE if afford else Color(0.6, 0.6, 0.6))
		txt_left("%d gold" % spec.cost, rect.position.x + 80, rect.position.y + 80, 28,
			Color(1.0, 0.85, 0.40) if afford else Color(0.6, 0.6, 0.6))
	var wave_rect := Rect2(W - 300, card_y, 270, 96)
	rr(wave_rect, Color(1.0, 0.55, 0.24) if not wave_active else Color(0.35, 0.35, 0.35), 16)
	txt("NEXT WAVE" if not wave_active else "WAVE %d..." % wave,
		wave_rect.get_center().x, wave_rect.get_center().y + 14, 38,
		Color(0.10, 0.06, 0.02) if not wave_active else Color.WHITE, 270)

extends "res://scripts/game_base.gd"
## Pearl Tea Lab — layer bubble-tea drinks in exact recipe order.
## Portrait 720x1280. Recipe card reads bottom-to-top; tap jars to pour each
## layer. A wrong jar still pours (and counts a mistake): finish flawed for
## fewer points, POUR AWAY to retry clean at a score cost, or ruin the drink
## at 3 mistakes. Serve 10 drinks to win the shift; 3 ruined ends it.

const ING := [
	{"name": "Tapioca Pearls", "short": "PEARLS", "card": "Pearls", "color": Color(0.23, 0.13, 0.10)},
	{"name": "Coconut Jelly", "short": "JELLY", "card": "Jelly", "color": Color(0.96, 0.93, 0.85)},
	{"name": "Taro Syrup", "short": "TARO", "card": "Taro Syrup", "color": Color(0.62, 0.45, 0.92)},
	{"name": "Mango Syrup", "short": "MANGO", "card": "Mango Syrup", "color": Color(1.0, 0.66, 0.22)},
	{"name": "Matcha Tea", "short": "MATCHA", "card": "Matcha Tea", "color": Color(0.42, 0.72, 0.34)},
	{"name": "Black Tea", "short": "BLACK TEA", "card": "Black Tea", "color": Color(0.72, 0.42, 0.18)},
	{"name": "Fresh Milk", "short": "MILK", "card": "Fresh Milk", "color": Color(0.99, 0.95, 0.88)},
	{"name": "Cheese Foam", "short": "FOAM", "card": "Cheese Foam", "color": Color(1.0, 0.90, 0.62)},
]
const DRINK_NAMES := ["Taro Cloud", "Mango Sunset", "Matcha Meadow", "Pearl Harbor",
	"Golden Hour", "Violet Velvet", "Tropical Lab", "Classic Pearl", "Foam Party",
	"Jelly Jewel", "Amber Dream", "Minty Matcha"]

var served: int = 0
var ruined: int = 0
var stars: int = 0
var recipe: Array = [0, 2, 5, 6]   # ingredient indices, bottom -> top
var filled: Array = []             # what is actually in the glass (incl. wrong)
var correct_count: int = 0
var mistakes: int = 0              # this attempt; 3 ruins the drink
var flaws: int = 0                 # mistakes + pours; 0 at serve = exact/star
var drink_name: String = "Taro Cloud"
var state: String = "play"         # play / celebrate / ruined
var state_t: float = 0.0
var banner: String = ""
var banner_t: float = 0.0
var shake_t: float = 0.0
var layer_t: float = 1.0           # pour-in animation of the newest layer
var tap_idx: int = -1
var tap_t: float = 0.0
var particles: Array = []
var ended: bool = false

func meta() -> Dictionary:
	return {"title": "Pearl Tea Lab", "tagline": "Layer it right, sip it bright.",
		"howto": ["Read the order card bottom-to-top.",
			"Tap ingredient jars to pour each layer in order.",
			"A wrong jar pours anyway - 3 mistakes ruin the drink.",
			"Pour away to retry clean. Serve 10 drinks to win the shift!"],
		"bg": Color(0.15, 0.09, 0.20), "accent": Color(1.0, 0.55, 0.75),
		"accent2": Color(0.45, 0.95, 0.80)}

func start_game() -> void:
	served = 0
	ruined = 0
	stars = 0
	ended = false
	particles.clear()
	_new_drink()

func _hud() -> void:
	ctx.set_hud("DRINK %d/10   STARS %d" % [mini(served + 1, 10), stars])

func _new_drink() -> void:
	var layers := 4
	if served >= 7:
		layers = 6
	elif served >= 3:
		layers = 5
	var base := rng.randi_range(0, 1)          # pearls or jelly
	var syrup := rng.randi_range(2, 3)         # taro or mango
	var tea := rng.randi_range(4, 5)           # matcha or black tea
	if layers == 4:
		if rng.randi_range(0, 1) == 0:
			recipe = [base, syrup, tea, 6]
		else:
			recipe = [base, tea, 6, 7]
	elif layers == 5:
		recipe = [base, syrup, tea, 6, 7]
	else:
		recipe = [base, 1 - base, syrup, tea, 6, 7]
	drink_name = DRINK_NAMES[rng.randi_range(0, DRINK_NAMES.size() - 1)]
	filled = []
	correct_count = 0
	mistakes = 0
	flaws = 0
	state = "play"
	layer_t = 1.0
	banner = "New order: " + drink_name + "!"
	banner_t = 1.6
	_hud()

func glass_center_x() -> float:
	return 522.0

func pour_rect() -> Rect2:
	return Rect2(392, top_pad + 558, 260, 78)

func jar_rect(i: int) -> Rect2:
	var col := i % 4
	var row := i / 4
	return Rect2(24 + col * 174, top_pad + 712 + row * 182, 158, 168)

func tap_ingredient(i: int) -> void:
	if state != "play" or ended:
		return
	tap_idx = i
	tap_t = 0.28
	filled.append(i)
	layer_t = 0.0
	if i == int(recipe[correct_count]):
		correct_count += 1
		ctx.add_score(20)
		ctx.sfx("pop", 0.9 + correct_count * 0.09)
		_splash(ING[i].color, 10)
		if correct_count >= recipe.size():
			_complete_drink()
		else:
			banner = "Nice layer!"
			banner_t = 0.8
	else:
		mistakes += 1
		flaws += 1
		shake_t = 0.45
		ctx.sfx("bad", 0.9)
		_splash(Color(0.95, 0.35, 0.35), 8)
		if mistakes >= 3:
			_ruin_drink()
		else:
			banner = "Wrong layer! Mistake %d/3" % mistakes
			banner_t = 1.4

func pour_away() -> void:
	if state != "play" or ended or filled.is_empty():
		return
	var cost := mini(30, maxi(ctx.score, 0))
	if cost > 0:
		ctx.add_score(-cost)
	filled = []
	correct_count = 0
	mistakes = 0
	flaws += 1
	layer_t = 1.0
	ctx.sfx("hurt", 1.25)
	banner = "Poured away (-%d pts). Fresh glass!" % cost
	banner_t = 1.5

func _complete_drink() -> void:
	var exact := flaws == 0
	var pts := 100 + recipe.size() * 20
	if exact:
		pts += 150
		stars += 1
	ctx.add_score(pts)
	served += 1
	state = "celebrate"
	state_t = 1.2
	banner = ("PERFECT! +%d and a star!" % pts) if exact else ("Served! +%d pts" % pts)
	banner_t = 1.2
	ctx.sfx("win" if exact else "coin")
	_splash(Color(1.0, 0.85, 0.35), 26)
	_hud()

func _ruin_drink() -> void:
	ruined += 1
	state = "ruined"
	state_t = 1.3
	banner = "Drink ruined! %d/3 ruined" % ruined
	banner_t = 1.3
	ctx.sfx("lose", 0.9)
	_hud()

func _splash(color: Color, n: int) -> void:
	var cx := glass_center_x()
	for k in range(n):
		particles.append({"pos": Vector2(cx + rng.randf_range(-70, 70), top_pad + 180),
			"vel": Vector2(rng.randf_range(-130, 130), rng.randf_range(-260, -60)),
			"life": rng.randf_range(0.45, 0.85), "color": color,
			"r": rng.randf_range(4.0, 9.0)})

func process_game(delta: float) -> void:
	super.process_game(delta)
	banner_t = maxf(0.0, banner_t - delta)
	shake_t = maxf(0.0, shake_t - delta)
	tap_t = maxf(0.0, tap_t - delta)
	layer_t = minf(1.0, layer_t + delta * 3.2)
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p.life -= delta
		p.vel.y += 620.0 * delta
		p.pos += p.vel * delta
		if p.life <= 0.0:
			particles.remove_at(i)
	if (state == "celebrate" or state == "ruined") and not ended:
		state_t -= delta
		if state_t <= 0.0:
			if served >= 10:
				ended = true
				ctx.end_game(true, "SHIFT COMPLETE!")
			elif ruined >= 3:
				ended = true
				ctx.end_game(false, "SHIFT OVER")
			else:
				_new_drink()

func handle_input(event: InputEvent) -> void:
	if not is_press(event):
		return
	var p := press_pos(event)
	if pour_rect().has_point(p):
		pour_away()
		return
	for i in range(ING.size()):
		if jar_rect(i).has_point(p):
			tap_ingredient(i)
			return

func smoke_exercise() -> Dictionary:
	start_game()
	for idx in recipe.duplicate():
		tap_ingredient(int(idx))
	var exact_ok := served == 1 and stars == 1 and state == "celebrate"
	process_game(1.35)  # advance to the next order
	var wrong := (int(recipe[0]) + 1) % ING.size()
	tap_ingredient(wrong)
	var mistake_ok := mistakes == 1 and filled.size() == 1 and correct_count == 0
	pour_away()
	var pour_ok := filled.is_empty() and mistakes == 0 and flaws >= 1
	return {"ok": exact_ok and mistake_ok and pour_ok, "served": served,
		"stars": stars, "score": ctx.score}

func _draw() -> void:
	grad_bg(Color(0.19, 0.11, 0.24), Color(0.07, 0.15, 0.20))
	# bunting across the top of the cafe
	for i in range(9):
		var bx := 30.0 + i * 82.0
		var cols := [Color(1.0, 0.55, 0.75), Color(0.45, 0.95, 0.80), Color(1.0, 0.85, 0.35)]
		draw_colored_polygon(PackedVector2Array([Vector2(bx, top_pad + 2),
			Vector2(bx + 56, top_pad + 2), Vector2(bx + 28, top_pad + 38)]), cols[i % 3])
	_draw_card()
	_draw_glass()
	_draw_info_panel()
	# next-layer hint + pour button
	if state == "play" and correct_count < recipe.size():
		txt("NEXT: " + String(ING[int(recipe[correct_count])].name).to_upper(),
			glass_center_x(), top_pad + 540, 29, Color(1.0, 0.90, 0.55), 330)
	var pr := pour_rect()
	var pour_live := state == "play" and not filled.is_empty()
	rr(pr, Color(0.85, 0.35, 0.40) if pour_live else Color(0.32, 0.30, 0.38), 20)
	txt("POUR AWAY", pr.get_center().x, pr.get_center().y + 2, 34,
		Color.WHITE if pour_live else Color(0.65, 0.65, 0.70), 260)
	txt("-30 pts", pr.get_center().x, pr.get_center().y + 32, 23,
		Color(1, 1, 1, 0.75) if pour_live else Color(0.55, 0.55, 0.60), 260)
	if banner_t > 0.0 and banner != "":
		txt(banner, W * 0.5, top_pad + 688, 35, Color(1.0, 0.95, 0.80), 690)
	for i in range(ING.size()):
		_draw_jar(i)
	txt("Tap jars in recipe order - bottom layer first", W * 0.5, H - 26, 26,
		Color(1, 1, 1, 0.55), 690)
	for p in particles:
		circ(p.pos, p.r, Color(p.color, clampf(p.life * 1.6, 0.0, 1.0)))
	if state == "celebrate" and flaws == 0:
		star(Vector2(glass_center_x(), top_pad + 150), 44.0 + sin(time * 9.0) * 6.0,
			Color(1.0, 0.85, 0.30), time * 1.5)

func _draw_card() -> void:
	var card := Rect2(24, top_pad + 52, 304, 446)
	rr(card, Color(0.98, 0.95, 0.89), 22)
	rr_outline(card, Color(1.0, 0.55, 0.75), 22, 4)
	txt("ORDER #%d" % mini(served + ruined + 1, 12), card.get_center().x,
		card.position.y + 44, 30, Color(0.45, 0.25, 0.40), 290)
	txt(drink_name, card.get_center().x, card.position.y + 84, 34,
		Color(0.25, 0.14, 0.30), 290)
	txt("TOP ^", card.position.x + card.size.x - 52, card.position.y + 116, 21,
		Color(0.55, 0.45, 0.55), 96)
	var stack_bottom := card.position.y + card.size.y - 34.0
	var row_h := 52.0
	for i in range(recipe.size()):
		var ing: Dictionary = ING[int(recipe[i])]
		var row_y := stack_bottom - (i + 1) * row_h
		var done := i < correct_count
		var is_next := state == "play" and i == correct_count
		if is_next:
			rr(Rect2(card.position.x + 10, row_y - 3, card.size.x - 20, row_h - 2),
				Color(1.0, 0.90, 0.55, 0.55 + 0.25 * sin(time * 6.0)), 12)
		rr(Rect2(card.position.x + 22, row_y + 4, 72, row_h - 12), ing.color, 9)
		rr_outline(Rect2(card.position.x + 22, row_y + 4, 72, row_h - 12),
			Color(0.35, 0.25, 0.35, 0.5), 9, 2)
		txt_left(ing.card, card.position.x + 104, row_y + 34, 25,
			Color(0.30, 0.20, 0.35) if not done else Color(0.55, 0.65, 0.55))
		if done:
			var c := Vector2(card.position.x + card.size.x - 34, row_y + 26)
			draw_line(c + Vector2(-13, 0), c + Vector2(-4, 10), Color(0.20, 0.75, 0.40), 6.0, true)
			draw_line(c + Vector2(-4, 10), c + Vector2(15, -12), Color(0.20, 0.75, 0.40), 6.0, true)
		elif is_next:
			var a := Vector2(card.position.x + card.size.x - 40, row_y + 26)
			draw_colored_polygon(PackedVector2Array([a + Vector2(-8, -13),
				a + Vector2(14, 0), a + Vector2(-8, 13)]), Color(0.90, 0.55, 0.10))
	txt("BOTTOM - pour this first", card.get_center().x,
		card.position.y + card.size.y - 10, 21, Color(0.55, 0.45, 0.55), 290)

func _draw_glass() -> void:
	var cx := glass_center_x()
	if shake_t > 0.0:
		cx += sin(time * 72.0) * 9.0 * shake_t
	var g_top := top_pad + 118.0
	var g_bot := top_pad + 494.0
	# straw behind the glass
	draw_line(Vector2(cx + 58, g_top - 62), Vector2(cx + 16, g_top + 130),
		Color(1.0, 0.45, 0.65), 22.0, true)
	draw_line(Vector2(cx + 58, g_top - 62), Vector2(cx + 16, g_top + 130),
		Color(1, 1, 1, 0.45), 7.0, true)
	# counter shadow
	circ(Vector2(cx, g_bot + 16), 96, Color(0, 0, 0, 0.30))
	# layers, bottom -> top, tapered with the glass
	var inner_bot := g_bot - 16.0
	var inner_top := g_top + 16.0
	var capacity := maxi(maxi(recipe.size(), filled.size()), 1)
	var lh := (inner_bot - inner_top) / float(capacity)
	for i in range(filled.size()):
		var ing: Dictionary = ING[int(filled[i])]
		var yb := inner_bot - i * lh
		var grow := layer_t if i == filled.size() - 1 else 1.0
		var yt := yb - lh * grow
		var hb := lerpf(76.0, 98.0, (g_bot - yb) / (g_bot - g_top))
		var ht := lerpf(76.0, 98.0, (g_bot - yt) / (g_bot - g_top))
		draw_colored_polygon(PackedVector2Array([Vector2(cx - hb, yb), Vector2(cx + hb, yb),
			Vector2(cx + ht, yt), Vector2(cx - ht, yt)]), ing.color)
		if int(filled[i]) == 0:  # pearls
			for k in range(6):
				circ(Vector2(cx - 58 + k * 23, yb - lh * 0.38), 10, Color(0.10, 0.06, 0.05))
				circ(Vector2(cx - 62 + k * 23, yb - lh * 0.42), 3.5, Color(1, 1, 1, 0.5))
		elif int(filled[i]) == 1:  # jelly cubes
			for k in range(5):
				rr(Rect2(cx - 62 + k * 27, yb - lh * 0.62, 20, 20),
					Color(1, 1, 1, 0.65), 5)
		elif int(filled[i]) == 7:  # foam bubbles
			for k in range(7):
				circ(Vector2(cx - 72 + k * 24, yt + 4), 13, Color(1.0, 0.95, 0.78))
		else:  # glossy sheen on liquid layers
			draw_line(Vector2(cx - ht * 0.55, yt + 6), Vector2(cx - hb * 0.55, yb - 6),
				Color(1, 1, 1, 0.28), 9.0, true)
	if filled.is_empty():
		txt("EMPTY", cx, (g_top + g_bot) * 0.5 + 12, 32, Color(1, 1, 1, 0.35), 200)
	# glass outline + rim + highlight
	var outline := PackedVector2Array([Vector2(cx - 104, g_top), Vector2(cx - 82, g_bot),
		Vector2(cx + 82, g_bot), Vector2(cx + 104, g_top)])
	draw_polyline(outline, Color(0.85, 0.95, 1.0, 0.85), 6.0, true)
	rr(Rect2(cx - 110, g_top - 12, 220, 20), Color(0.85, 0.95, 1.0, 0.55), 9)
	draw_line(Vector2(cx - 84, g_top + 34), Vector2(cx - 66, g_bot - 40),
		Color(1, 1, 1, 0.35), 10.0, true)
	if state == "ruined":
		draw_line(Vector2(cx - 60, g_top + 70), Vector2(cx + 60, g_bot - 70),
			Color(0.95, 0.30, 0.30), 14.0, true)
		draw_line(Vector2(cx + 60, g_top + 70), Vector2(cx - 60, g_bot - 70),
			Color(0.95, 0.30, 0.30), 14.0, true)

func _draw_info_panel() -> void:
	var panel := Rect2(24, top_pad + 514, 304, 150)
	rr(panel, Color(0.10, 0.07, 0.16, 0.85), 20)
	txt_left("SERVED", panel.position.x + 22, panel.position.y + 40, 25, Color(1, 1, 1, 0.75))
	for i in range(10):
		var c := Vector2(panel.position.x + 128 + i * 17, panel.position.y + 32)
		circ(c, 7, Color(0.45, 0.95, 0.80) if i < served else Color(1, 1, 1, 0.22))
	txt_left("STARS", panel.position.x + 22, panel.position.y + 84, 25, Color(1, 1, 1, 0.75))
	for i in range(10):
		star(Vector2(panel.position.x + 128 + i * 17, panel.position.y + 76), 9,
			Color(1.0, 0.85, 0.30) if i < stars else Color(1, 1, 1, 0.20))
	txt_left("LIVES", panel.position.x + 22, panel.position.y + 128, 25, Color(1, 1, 1, 0.75))
	for i in range(3):
		_heart(Vector2(panel.position.x + 122 + i * 34, panel.position.y + 118), 14,
			Color(1.0, 0.40, 0.55) if i < 3 - ruined else Color(1, 1, 1, 0.18))
	txt_left("MISS", panel.position.x + 208, panel.position.y + 128, 21, Color(1, 1, 1, 0.75))
	for i in range(3):
		circ(Vector2(panel.position.x + 262 + i * 16, panel.position.y + 119), 6,
			Color(0.95, 0.35, 0.35) if i < mistakes else Color(1, 1, 1, 0.22))

func _heart(c: Vector2, r: float, color: Color) -> void:
	circ(c + Vector2(-r * 0.45, -r * 0.25), r * 0.55, color)
	circ(c + Vector2(r * 0.45, -r * 0.25), r * 0.55, color)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.95, -r * 0.05),
		c + Vector2(r * 0.95, -r * 0.05), c + Vector2(0, r * 1.05)]), color)

func _draw_jar(i: int) -> void:
	var ing: Dictionary = ING[i]
	var rect := jar_rect(i)
	if tap_idx == i and tap_t > 0.0:
		rect = rect.grow(5.0)
	# shelf shadow + glass body
	rr(Rect2(rect.position + Vector2(0, 8), rect.size), Color(0, 0, 0, 0.35), 22)
	rr(rect, Color(0.96, 0.97, 1.0, 0.16), 22)
	# ingredient fill
	var fill := Rect2(rect.position + Vector2(10, 52), Vector2(rect.size.x - 20, rect.size.y - 64))
	rr(fill, ing.color, 16)
	if i == 0:
		for k in range(8):
			circ(fill.position + Vector2(24 + (k % 4) * 32, 34 + (k / 4) * 40), 12,
				Color(0.10, 0.06, 0.05))
	elif i == 1:
		for k in range(6):
			rr(Rect2(fill.position + Vector2(16 + (k % 3) * 42, 20 + (k / 3) * 44), Vector2(30, 30)),
				Color(1, 1, 1, 0.75), 7)
	elif i == 7:
		for k in range(5):
			circ(fill.position + Vector2(26 + k * 27, 18), 15, Color(1.0, 0.96, 0.82))
	else:
		draw_line(fill.position + Vector2(22, 12), fill.position + Vector2(22, fill.size.y - 14),
			Color(1, 1, 1, 0.35), 10.0, true)
	# lid + label
	rr(Rect2(rect.position + Vector2(14, 6), Vector2(rect.size.x - 28, 30)),
		Color(0.30, 0.22, 0.38), 12)
	rr(Rect2(rect.position + Vector2(8, rect.size.y - 52), Vector2(rect.size.x - 16, 42)),
		Color(0.98, 0.95, 0.89), 12)
	txt(ing.short, rect.get_center().x, rect.position.y + rect.size.y - 22, 25,
		Color(0.25, 0.15, 0.30), rect.size.x - 12)
	if tap_idx == i and tap_t > 0.0:
		rr_outline(rect, Color.WHITE, 22, 5)

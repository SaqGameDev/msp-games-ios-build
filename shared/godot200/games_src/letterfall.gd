extends "res://scripts/game_base.gd"
## Letterfall — tap falling letters in order to spell the target word.

const WORDS := ["CAT", "DOG", "SUN", "EGG", "FISH", "BIRD", "CAKE", "STAR", "MOON", "RAIN",
	"APPLE", "HOUSE", "WATER", "HAPPY", "TIGER", "PIANO", "GARDEN", "ROCKET", "BANANA",
	"ORANGE", "PURPLE", "SCHOOL", "FRIEND", "SUMMER", "WINTER", "JUNGLE", "CASTLE",
	"DRAGON", "PLANET", "RAINBOW", "JOURNEY", "CAPTAIN", "DIAMOND", "ELEPHANT", "ADVENTURE"]

var word: String = "CAT"
var progress: int = 0
var words_done: int = 0
var time_left: float = 90.0
var tiles: Array = []  # {pos, ch, speed, wob}
var spawn_t: float = 0.0
var flash_t: float = 0.0
var flash_ok: bool = true

func meta() -> Dictionary:
	return {"title": "Letterfall", "tagline": "Spell it before it lands.",
		"howto": ["Letters fall from the sky. Tap them in order",
			"to spell the word at the top.",
			"Wrong taps cost 2 seconds. Landed letters cost time too.",
			"Finish words to earn time and points."],
		"bg": Color(0.06, 0.12, 0.28), "accent": Color(1.0, 0.84, 0.35), "accent2": Color(0.51, 0.90, 1.0)}

func start_game() -> void:
	words_done = 0
	time_left = 90.0
	tiles.clear()
	spawn_t = 0.2
	_next_word()

func _next_word() -> void:
	var pool: Array = []
	for w in WORDS:
		if w.length() <= 3 + mini(words_done / 2, 6):
			pool.append(w)
	word = pool[rng.randi_range(0, pool.size() - 1)]
	progress = 0
	ctx.set_hud("WORDS %d" % words_done)

func needed() -> String:
	return word[progress] if progress < word.length() else ""

func process_game(delta: float) -> void:
	super.process_game(delta)
	time_left -= delta
	flash_t = maxf(0.0, flash_t - delta)
	if time_left <= 0.0:
		time_left = 0.0
		ctx.end_game(words_done >= 8, "TIME UP!  %d WORDS" % words_done)
		return
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = clampf(0.95 - words_done * 0.05, 0.42, 0.95)
		_spawn_tile()
	for i in range(tiles.size() - 1, -1, -1):
		var t: Dictionary = tiles[i]
		t.pos.y += t.speed * delta
		t.pos.x += sin(time * 2.4 + t.wob) * 18.0 * delta
		if t.pos.y > H - 70.0:
			tiles.remove_at(i)
			if t.ch == needed():
				time_left -= 2.0
				ctx.sfx("bad", 0.8)
	ctx.set_hud("WORDS %d    %ds" % [words_done, int(ceil(time_left))])

func _spawn_tile() -> void:
	var ch: String
	if rng.randf() < 0.55:
		# a letter still needed in this word
		var rest := word.substr(progress)
		ch = rest[rng.randi_range(0, rest.length() - 1)]
	else:
		ch = String.chr(rng.randi_range(65, 90))
	tiles.append({"pos": Vector2(rng.randf_range(70, W - 70), top_pad + 150.0), "ch": ch,
		"speed": rng.randf_range(120, 165) + words_done * 9.0, "wob": rng.randf_range(0, TAU)})

func tap_at(pos: Vector2) -> bool:
	# nearest tile within reach
	var best_i := -1
	var best_d := 96.0
	for i in range(tiles.size()):
		var d: float = pos.distance_to(tiles[i].pos)
		if d < best_d:
			best_d = d
			best_i = i
	if best_i == -1:
		return false
	var t: Dictionary = tiles[best_i]
	tiles.remove_at(best_i)
	if t.ch == needed():
		progress += 1
		ctx.add_score(20)
		ctx.sfx("pop", 1.0 + progress * 0.07)
		flash_ok = true
		flash_t = 0.25
		if progress >= word.length():
			words_done += 1
			var bonus := 100 + word.length() * 25
			ctx.add_score(bonus)
			time_left += 6.0
			ctx.sfx("good")
			tiles.clear()
			_next_word()
		return true
	time_left -= 2.0
	ctx.sfx("bad")
	flash_ok = false
	flash_t = 0.25
	return false

func handle_input(event: InputEvent) -> void:
	if is_press(event):
		tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
	tiles.append({"pos": Vector2(W * 0.5, H * 0.5), "ch": needed(), "speed": 0.0, "wob": 0.0})
	var before := progress
	var ok := tap_at(Vector2(W * 0.5, H * 0.5))
	return {"ok": ok and (progress > before or words_done > 0), "word": word}

func _draw() -> void:
	grad_bg(Color(0.06, 0.12, 0.30), Color(0.12, 0.26, 0.48))
	for i in range(40):
		var sx := fmod(i * 197.0, W)
		var sy := fmod(i * 311.0 + time * 12.0, H)
		circ(Vector2(sx, sy), 2.4, Color(1, 1, 1, 0.35))
	# word banner
	var bw := minf(W - 80.0, word.length() * 86.0 + 40.0)
	var banner := Rect2(W * 0.5 - bw * 0.5, top_pad + 14, bw, 104)
	var bcol := Color(0.10, 0.20, 0.42)
	if flash_t > 0.0:
		bcol = Color(0.14, 0.42, 0.26) if flash_ok else Color(0.48, 0.16, 0.16)
	rr(banner, bcol, 24)
	rr_outline(banner, Color(1.0, 0.84, 0.35), 24, 3)
	var slot := bw / word.length()
	for i in range(word.length()):
		var cx := banner.position.x + slot * (i + 0.5)
		var col := Color(0.51, 1.0, 0.72) if i < progress else Color.WHITE
		if i == progress:
			circ(Vector2(cx, banner.position.y + 52), 38 + sin(time * 6.0) * 3.0, Color(1.0, 0.84, 0.35, 0.30))
		txt(word[i], cx, banner.position.y + 74, 62, col, slot)
	# time bar
	var mw := W - 160.0
	rr(Rect2(80, H - 52, mw, 20), Color(0, 0, 0, 0.45), 10)
	rr(Rect2(80, H - 52, mw * clampf(time_left / 90.0, 0.0, 1.0), 20),
		Color(0.51, 0.90, 1.0) if time_left > 15.0 else Color(1.0, 0.4, 0.35), 10)
	# tiles
	for t in tiles:
		var p: Vector2 = t.pos
		var is_needed: bool = t.ch == needed()
		var col := Color(1.0, 0.84, 0.35) if is_needed else Color(0.85, 0.90, 1.0)
		rr(Rect2(p - Vector2(42, 42), Vector2(84, 84)), Color(0, 0, 0, 0.30), 20)
		rr(Rect2(p - Vector2(42, 46), Vector2(84, 84)), col, 20)
		txt(t.ch, p.x, p.y + 16, 56, Color(0.08, 0.12, 0.30), 84)

extends "res://scripts/game_base.gd"
## Stroop Color Clash — portrait 720x1280. A colour word flashes up in
## mismatched ink; tap the button matching the INK, not the word. Twenty
## correct answers win, three hearts, and the per-word clock shrinks as
## you climb. Buttons grow from four to six colours along the way.

const WIN_CORRECT: int = 20
const NAMES: Array = ["RED", "BLUE", "GREEN", "YELLOW", "PURPLE", "ORANGE"]
const COLORS: Array = [Color(0.92, 0.24, 0.26), Color(0.22, 0.48, 0.98),
    Color(0.24, 0.80, 0.38), Color(0.98, 0.82, 0.16),
    Color(0.66, 0.34, 0.96), Color(0.98, 0.52, 0.16)]
const DARK_TEXT: Array = [false, false, false, true, false, true]

var correct: int = 0
var hearts: int = 3
var streak: int = 0
var best_streak: int = 0
var word_i: int = 0
var ink_i: int = 1
var options: Array = []
var word_timer: float = 4.0
var word_limit: float = 4.0
var state: String = "play"
var state_t: float = 0.0
var pending_end: int = 0
var flash_i: int = -1
var flash_good: bool = false
var shake_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Stroop Color Clash",
        "tagline": "Trust the ink, not the word!",
        "howto": ["A colour word appears in mismatched ink.",
            "Tap the button that matches the INK colour.",
            "Ignore what the word says - it is lying to you.",
            "Get 20 right to win. You have 3 hearts!"],
        "bg": Color(0.08, 0.09, 0.20), "accent": Color(0.98, 0.82, 0.16),
        "accent2": Color(0.92, 0.24, 0.46)}

func start_game() -> void:
    correct = 0
    hearts = 3
    streak = 0
    best_streak = 0
    state = "play"
    pending_end = 0
    flash_i = -1
    shake_t = 0.0
    particles = []
    msg = "Tap the INK colour, not the word!"
    msg_t = 3.0
    _new_word()
    _update_hud()

func _option_count() -> int:
    if correct >= 14:
        return 6
    if correct >= 7:
        return 5
    return 4

func _new_word() -> void:
    ink_i = rng.randi_range(0, 5)
    word_i = rng.randi_range(0, 5)
    while word_i == ink_i:
        word_i = rng.randi_range(0, 5)
    var pool: Array = []
    for i in range(6):
        if i != ink_i:
            pool.append(i)
    pool.shuffle()
    options = [ink_i]
    # The lying word itself is almost always among the traps.
    if int(pool[0]) != word_i and rng.randf() < 0.85:
        options.append(word_i)
        pool.erase(word_i)
    var want: int = _option_count()
    var k: int = 0
    while options.size() < want and k < pool.size():
        options.append(int(pool[k]))
        k += 1
    options.shuffle()
    word_limit = maxf(1.55, 4.1 - float(correct) * 0.115)
    word_timer = word_limit
    flash_i = -1
    state = "play"

func _update_hud() -> void:
    if ctx == null:
        return
    ctx.set_hud("CORRECT %d/%d   HEARTS %d   STREAK %d" % [correct,
        WIN_CORRECT, maxi(hearts, 0), streak])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-260, 260),
            rng.randf_range(-380, -40)), "t": 0.0, "col": col})

func _btn_rect(i: int) -> Rect2:
    var bw: float = 300.0
    var bh: float = 104.0
    var gap: float = 24.0
    var col: int = i % 2
    var row: int = i / 2
    var x0: float = W * 0.5 - (bw * 2.0 + gap) * 0.5
    return Rect2(x0 + float(col) * (bw + gap),
        H - 500.0 + float(row) * (bh + 20.0), bw, bh)

func _card_rect() -> Rect2:
    return Rect2(70.0, top_pad + 150.0, W - 140.0, 300.0)

func _resolve(good: bool, picked: int) -> void:
    flash_i = picked
    flash_good = good
    state = "flash"
    state_t = 0.42
    if good:
        correct += 1
        streak += 1
        best_streak = maxi(best_streak, streak)
        var pts: int = 10 + int(word_timer * 5.0) + mini(streak, 8)
        _add(pts)
        var ink_col: Color = COLORS[ink_i]
        _burst(_card_rect().get_center(), ink_col, 24)
        _sfx("good", 1.0 + float(mini(streak, 10)) * 0.03)
        msg = "Yes! The ink was %s. +%d" % [String(NAMES[ink_i]), pts]
        if correct >= WIN_CORRECT:
            pending_end = 1
    else:
        hearts -= 1
        streak = 0
        shake_t = 0.35
        _sfx("hurt", 0.95)
        if picked < 0:
            msg = "Too slow! The ink was %s." % String(NAMES[ink_i])
        else:
            msg = "That was the word talking! Ink: %s." % String(NAMES[ink_i])
        if hearts <= 0:
            pending_end = -1
    msg_t = 2.2
    _update_hud()

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    for i in range(options.size()):
        if _btn_rect(i).has_point(p):
            var picked: int = int(options[i])
            _resolve(picked == ink_i, i)
            return true
    _sfx("ui", 0.7)
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if shake_t > 0.0:
        shake_t -= delta
    if state == "play":
        word_timer -= delta
        if word_timer <= 0.0:
            word_timer = 0.0
            _resolve(false, -1)
    elif state == "flash":
        state_t -= delta
        if state_t <= 0.0:
            if pending_end != 0:
                state = "over"
                _update_hud()
                if ctx != null:
                    if pending_end > 0:
                        ctx.end_game(true, "INK MASTER - %d CORRECT!" % correct)
                    else:
                        ctx.end_game(false, "%d OF %d - BRAIN FRIED!" % [correct,
                            WIN_CORRECT])
            else:
                _new_word()
                _update_hud()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 640.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 1.0:
            kept.append(d)
    particles = kept

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
    if state != "play":
        _new_word()
    var before: int = correct
    var target: int = -1
    for i in range(options.size()):
        if int(options[i]) == ink_i:
            target = i
    if target < 0:
        return {"ok": false, "reason": "ink not in options"}
    tap_at(_btn_rect(target).get_center())
    return {"ok": correct == before + 1, "correct": correct,
        "ink": String(NAMES[ink_i]), "word": String(NAMES[word_i])}

func _draw_heart(p: Vector2, r: float, col: Color) -> void:
    circ(p + Vector2(-r * 0.48, -r * 0.25), r * 0.55, col)
    circ(p + Vector2(r * 0.48, -r * 0.25), r * 0.55, col)
    var pts: PackedVector2Array = PackedVector2Array([
        p + Vector2(-r * 0.95, -r * 0.05), p + Vector2(r * 0.95, -r * 0.05),
        p + Vector2(0, r * 1.05)])
    draw_colored_polygon(pts, col)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.07, 0.08, 0.22), Color(0.20, 0.10, 0.34))
    # lab backdrop: colour swatch columns and spotlights
    for i in range(6):
        var c: Color = COLORS[i]
        var sx: float = 34.0 + float(i) * 118.0
        rr(Rect2(sx, top_pad + 8.0, 64.0, 54.0),
            Color(c.r, c.g, c.b, 0.30), 12)
        rr_outline(Rect2(sx, top_pad + 8.0, 64.0, 54.0),
            Color(c.r, c.g, c.b, 0.75), 12, 3)
    var beam: PackedVector2Array = PackedVector2Array([
        Vector2(W * 0.5, top_pad + 60.0), Vector2(60, top_pad + 470.0),
        Vector2(W - 60, top_pad + 470.0)])
    draw_colored_polygon(beam, Color(1, 1, 1, 0.05))
    # hearts and progress pips
    for i in range(3):
        var hp: Vector2 = Vector2(66.0 + float(i) * 56.0, top_pad + 102.0)
        var hc: Color = Color(0.95, 0.30, 0.42) if i < hearts else Color(1, 1, 1, 0.18)
        _draw_heart(hp, 20.0, hc)
    for i in range(WIN_CORRECT):
        var pip: Vector2 = Vector2(W * 0.5 - 190.0 + float(i % 10) * 42.0,
            top_pad + 92.0 + float(i / 10) * 34.0)
        var pc: Color = Color(1, 1, 1, 0.20)
        if i < correct:
            pc = Color(0.45, 0.95, 0.60)
        elif i == correct:
            pc = Color(0.98, 0.85, 0.40)
        circ(pip, 13.0, pc)
    txt("STREAK x%d" % streak, W - 110.0, top_pad + 112.0, 28,
        Color(0.98, 0.85, 0.40), 200.0)
    # the clash card
    var card: Rect2 = _card_rect()
    var shake: float = 0.0
    if shake_t > 0.0:
        shake = sin(time * 70.0) * 12.0 * shake_t / 0.35
    card.position.x += shake
    var bob: float = sin(time * 2.2) * 5.0
    card.position.y += bob
    rr(Rect2(card.position.x, card.position.y + 10.0, card.size.x,
        card.size.y), Color(0, 0, 0, 0.40), 30)
    rr(card, Color(0.96, 0.97, 1.0), 30)
    var ink_col: Color = COLORS[ink_i]
    rr_outline(card, ink_col, 30, 7)
    txt("WHAT COLOUR IS THE INK?", card.get_center().x,
        card.position.y + 58.0, 28, Color(0.35, 0.38, 0.55), card.size.x - 40.0)
    var wname: String = NAMES[word_i]
    var wsize: int = 118
    if wname.length() >= 6:
        wsize = 96
    txt(wname, card.get_center().x, card.position.y + 196.0, wsize,
        ink_col, card.size.x - 30.0)
    txt("...but the word says otherwise", card.get_center().x,
        card.position.y + 254.0, 26, Color(0.55, 0.58, 0.72), card.size.x - 40.0)
    # per-word timer bar
    var tfrac: float = clampf(word_timer / maxf(word_limit, 0.01), 0.0, 1.0)
    var bar: Rect2 = Rect2(90.0, top_pad + 486.0, W - 180.0, 22.0)
    rr(bar, Color(0, 0, 0, 0.45), 11)
    var bar_col: Color = Color(0.45, 0.95, 0.60)
    if tfrac < 0.35:
        bar_col = Color(0.95, 0.35, 0.32)
    elif tfrac < 0.6:
        bar_col = Color(0.98, 0.82, 0.25)
    if tfrac > 0.0:
        rr(Rect2(bar.position.x, bar.position.y, bar.size.x * tfrac,
            bar.size.y), bar_col, 11)
    txt("%.1fs" % maxf(word_timer, 0.0), W * 0.5, top_pad + 545.0, 30,
        Color(1, 1, 1, 0.85), 200.0)
    # answer buttons
    for i in range(options.size()):
        var ci: int = int(options[i])
        var c: Color = COLORS[ci]
        var br: Rect2 = _btn_rect(i)
        var lift: float = 0.0
        if state == "flash" and flash_i == i:
            lift = -8.0 if flash_good else 4.0
        br.position.y += lift
        rr(Rect2(br.position.x, br.position.y + 7.0, br.size.x, br.size.y),
            Color(0, 0, 0, 0.40), 22)
        rr(br, c, 22)
        rr(Rect2(br.position.x + 14.0, br.position.y + 10.0, br.size.x - 28.0,
            30.0), Color(1, 1, 1, 0.28), 14)
        var outline: Color = Color(1, 1, 1, 0.85)
        var ow: int = 3
        if state == "flash" and ci == ink_i:
            outline = Color(0.55, 1.0, 0.65)
            ow = 7
        elif state == "flash" and flash_i == i and not flash_good:
            outline = Color(0.15, 0.05, 0.05)
            ow = 7
        rr_outline(br, outline, 22, ow)
        var dark: bool = DARK_TEXT[ci]
        var tc: Color = Color(0.16, 0.13, 0.04) if dark else Color.WHITE
        txt(String(NAMES[ci]), br.get_center().x, br.get_center().y + 19.0,
            46, tc, br.size.x - 16.0)
        if state == "flash" and flash_i == i:
            txt("YES!" if flash_good else "NO!", br.get_center().x,
                br.position.y - 12.0, 34,
                Color(0.55, 1.0, 0.65) if flash_good else Color(0.98, 0.45, 0.42),
                200.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 1.0
        star(ppos, 9.0 * a + 3.0, Color(pcol.r, pcol.g, pcol.b, a),
            float(pd["t"]) * 6.0)
    var pill: Rect2 = Rect2(50.0, H - 118.0, W - 100.0, 52.0)
    rr(pill, Color(0.05, 0.06, 0.20, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Ink wins. The word is a trickster."
    txt(line, W * 0.5, H - 84.0, 25, Color.WHITE, W - 130.0)

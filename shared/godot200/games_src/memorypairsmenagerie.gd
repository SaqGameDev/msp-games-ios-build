extends "res://scripts/game_base.gd"
## Memory Pairs Menagerie - a 4x3 grid of animal cards.
## Six animals hide in pairs: fox, owl, turtle, frog, cat and
## fish. Tap two cards to flip them. Matching pairs stay face-up,
## mismatches flip back after a short peek. Match all six pairs
## to win - the fewer flips you use, the bigger the bonus.
## More than 40 flips and the menagerie closes for the day.

const PAIRS: int = 6
const MAX_FLIPS: int = 40
const NAMES: Array = ["FOX", "OWL", "TURTLE", "FROG", "CAT", "FISH"]
const CARD_W: float = 150.0
const CARD_H: float = 196.0

var deck: Array = []
var face_up: Array = []
var matched: Array = []
var flip_anim: Array = []
var first_pick: int = -1
var pending_a: int = -1
var pending_b: int = -1
var lock_t: float = 0.0
var flips: int = 0
var matched_pairs: int = 0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Memory Pairs Menagerie", "tagline": "Find all six animal pairs!", "howto": ["Tap two cards to flip them over.", "Matching animals stay face-up.", "Mismatches flip back - remember where they were!", "Match all 6 pairs within 40 flips to win."], "bg": Color(0.16, 0.30, 0.24), "accent": Color(0.98, 0.76, 0.34), "accent2": Color(0.52, 0.85, 0.55)}

func start_game() -> void:
    deck = [0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5]
    deck.shuffle()
    face_up = []
    matched = []
    flip_anim = []
    for i in range(12):
        face_up.append(false)
        matched.append(false)
        flip_anim.append(0.0)
    first_pick = -1
    pending_a = -1
    pending_b = -1
    lock_t = 0.0
    flips = 0
    matched_pairs = 0
    state = "play"
    particles = []
    msg = "Tap a card - find the fox, owl, turtle and friends!"
    msg_t = 3.6
    _update_hud()

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("PAIRS %d/%d   FLIPS %d/%d" % [matched_pairs, PAIRS, flips, MAX_FLIPS])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _say(text: String) -> void:
    msg = text
    msg_t = 3.0

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-170.0, 170.0), rng.randf_range(-320.0, -70.0)), "t": 0.0, "col": col})

func _card_rect(i: int) -> Rect2:
    var col: int = i % 4
    var row: int = i / 4
    return Rect2(36.0 + float(col) * 166.0, top_pad + 176.0 + float(row) * 214.0, CARD_W, CARD_H)

func flip_card(i: int) -> bool:
    if state != "play" or lock_t > 0.0:
        return false
    if i < 0 or i > 11 or bool(face_up[i]) or bool(matched[i]):
        return false
    face_up[i] = true
    flip_anim[i] = 0.28
    flips += 1
    _sfx("pop", 1.05)
    if first_pick == -1:
        first_pick = i
        _say("A %s! Where is its twin?" % str(NAMES[int(deck[i])]))
        _update_hud()
        return true
    var a: int = first_pick
    first_pick = -1
    if int(deck[a]) == int(deck[i]):
        matched[a] = true
        matched[i] = true
        matched_pairs += 1
        _sfx("good", 1.15)
        _burst(_card_rect(a).get_center(), Color(0.98, 0.82, 0.40), 16)
        _burst(_card_rect(i).get_center(), Color(0.52, 0.95, 0.60), 16)
        if ctx != null:
            ctx.add_score(100)
        _say("Pair of %ss! %d of %d found." % [str(NAMES[int(deck[i])]).to_lower(), matched_pairs, PAIRS])
        _update_hud()
        if matched_pairs >= PAIRS:
            state = "over"
            var bonus: int = maxi(0, 600 - flips * 15)
            _sfx("win")
            if ctx != null:
                ctx.add_score(bonus)
                ctx.end_game(true, "ALL PAIRS IN %d FLIPS! BONUS +%d" % [flips, bonus])
        elif flips > MAX_FLIPS:
            _lose()
        return true
    pending_a = a
    pending_b = i
    lock_t = 0.8
    _sfx("bad", 0.85)
    _say("A %s and a %s - no match. Remember them!" % [str(NAMES[int(deck[a])]).to_lower(), str(NAMES[int(deck[i])]).to_lower()])
    _update_hud()
    return true

func _lose() -> void:
    if state != "play":
        return
    state = "over"
    _sfx("lose")
    if ctx != null:
        ctx.end_game(false, "OUT OF FLIPS WITH %d/%d PAIRS" % [matched_pairs, PAIRS])

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    for i in range(flip_anim.size()):
        if float(flip_anim[i]) > 0.0:
            flip_anim[i] = maxf(0.0, float(flip_anim[i]) - delta)
    if lock_t > 0.0:
        lock_t -= delta
        if lock_t <= 0.0:
            lock_t = 0.0
            if pending_a >= 0:
                face_up[pending_a] = false
                flip_anim[pending_a] = 0.28
            if pending_b >= 0:
                face_up[pending_b] = false
                flip_anim[pending_b] = 0.28
            pending_a = -1
            pending_b = -1
            if flips > MAX_FLIPS and matched_pairs < PAIRS:
                _lose()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 540.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.9:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if not is_press(event):
        return
    var p: Vector2 = press_pos(event)
    for i in range(12):
        if _card_rect(i).grow(4.0).has_point(p):
            flip_card(i)
            return

func smoke_exercise() -> Dictionary:
    if deck.size() != 12:
        deck = [0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5]
    state = "play"
    face_up = []
    matched = []
    flip_anim = []
    for i in range(12):
        face_up.append(false)
        matched.append(false)
        flip_anim.append(0.0)
    first_pick = -1
    pending_a = -1
    pending_b = -1
    lock_t = 0.0
    flips = 0
    matched_pairs = 0
    var a: int = -1
    var b: int = -1
    for i in range(12):
        for j in range(i + 1, 12):
            if int(deck[i]) == int(deck[j]) and a == -1:
                a = i
                b = j
    var first_ok: bool = flip_card(a)
    var second_ok: bool = flip_card(b)
    var ok: bool = a >= 0 and first_ok and second_ok and matched_pairs == 1 and flips == 2
    return {"ok": ok, "matched_pairs": matched_pairs, "flips": flips, "pair_at": [a, b]}

func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
    var pts: PackedVector2Array = PackedVector2Array()
    for k in range(40):
        var ang: float = float(k) * TAU / 40.0
        pts.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
    draw_colored_polygon(pts, col)

func _eye(c: Vector2, r: float) -> void:
    circ(c, r, Color.WHITE)
    circ(c, r * 0.55, Color(0.12, 0.12, 0.16))
    circ(c + Vector2(r * 0.25, -r * 0.25), r * 0.22, Color.WHITE)

func _draw_animal(c: Vector2, animal: int) -> void:
    if animal == 0:
        var ear_l: PackedVector2Array = PackedVector2Array([c + Vector2(-42.0, -18.0), c + Vector2(-38.0, -58.0), c + Vector2(-8.0, -34.0)])
        var ear_r: PackedVector2Array = PackedVector2Array([c + Vector2(42.0, -18.0), c + Vector2(38.0, -58.0), c + Vector2(8.0, -34.0)])
        draw_colored_polygon(ear_l, Color(0.90, 0.48, 0.20))
        draw_colored_polygon(ear_r, Color(0.90, 0.48, 0.20))
        var face: PackedVector2Array = PackedVector2Array([c + Vector2(-44.0, -30.0), c + Vector2(44.0, -30.0), c + Vector2(30.0, 22.0), c + Vector2(0, 56.0), c + Vector2(-30.0, 22.0)])
        draw_colored_polygon(face, Color(0.95, 0.55, 0.24))
        var muzzle: PackedVector2Array = PackedVector2Array([c + Vector2(-26.0, 18.0), c + Vector2(26.0, 18.0), c + Vector2(0, 56.0)])
        draw_colored_polygon(muzzle, Color(0.99, 0.95, 0.88))
        _eye(c + Vector2(-19.0, -8.0), 8.0)
        _eye(c + Vector2(19.0, -8.0), 8.0)
        circ(c + Vector2(0, 42.0), 8.0, Color(0.16, 0.12, 0.12))
    elif animal == 1:
        var tuft_l: PackedVector2Array = PackedVector2Array([c + Vector2(-38.0, -30.0), c + Vector2(-30.0, -60.0), c + Vector2(-8.0, -40.0)])
        var tuft_r: PackedVector2Array = PackedVector2Array([c + Vector2(38.0, -30.0), c + Vector2(30.0, -60.0), c + Vector2(8.0, -40.0)])
        draw_colored_polygon(tuft_l, Color(0.45, 0.32, 0.55))
        draw_colored_polygon(tuft_r, Color(0.45, 0.32, 0.55))
        _ellipse(c + Vector2(0, 4.0), 44.0, 54.0, Color(0.55, 0.40, 0.66))
        _ellipse(c + Vector2(0, 28.0), 27.0, 30.0, Color(0.88, 0.80, 0.94))
        circ(c + Vector2(-18.0, -16.0), 17.0, Color(0.99, 0.95, 0.85))
        circ(c + Vector2(18.0, -16.0), 17.0, Color(0.99, 0.95, 0.85))
        _eye(c + Vector2(-18.0, -16.0), 10.0)
        _eye(c + Vector2(18.0, -16.0), 10.0)
        var beak: PackedVector2Array = PackedVector2Array([c + Vector2(-9.0, 2.0), c + Vector2(9.0, 2.0), c + Vector2(0, 16.0)])
        draw_colored_polygon(beak, Color(0.98, 0.70, 0.26))
        for k in range(3):
            draw_arc(c + Vector2(-14.0 + float(k) * 14.0, 34.0), 8.0, PI * 0.1, PI * 0.9, 14, Color(0.55, 0.40, 0.66), 4.0, true)
    elif animal == 2:
        circ(c + Vector2(-40.0, 34.0), 13.0, Color(0.42, 0.72, 0.42))
        circ(c + Vector2(40.0, 34.0), 13.0, Color(0.42, 0.72, 0.42))
        circ(c + Vector2(48.0, -22.0), 19.0, Color(0.55, 0.82, 0.50))
        _eye(c + Vector2(53.0, -27.0), 6.0)
        _ellipse(c + Vector2(-6.0, 8.0), 48.0, 42.0, Color(0.28, 0.58, 0.34))
        _ellipse(c + Vector2(-6.0, 4.0), 38.0, 32.0, Color(0.40, 0.72, 0.42))
        circ(c + Vector2(-22.0, -10.0), 12.0, Color(0.28, 0.58, 0.34))
        circ(c + Vector2(12.0, -12.0), 12.0, Color(0.28, 0.58, 0.34))
        circ(c + Vector2(-6.0, 16.0), 13.0, Color(0.28, 0.58, 0.34))
        draw_arc(c + Vector2(48.0, -14.0), 9.0, PI * 0.15, PI * 0.75, 14, Color(0.20, 0.42, 0.24), 4.0, true)
    elif animal == 3:
        circ(c + Vector2(-26.0, -38.0), 17.0, Color(0.42, 0.80, 0.40))
        circ(c + Vector2(26.0, -38.0), 17.0, Color(0.42, 0.80, 0.40))
        _eye(c + Vector2(-26.0, -40.0), 11.0)
        _eye(c + Vector2(26.0, -40.0), 11.0)
        _ellipse(c + Vector2(0, 8.0), 50.0, 42.0, Color(0.50, 0.86, 0.46))
        _ellipse(c + Vector2(0, 30.0), 30.0, 20.0, Color(0.86, 0.96, 0.70))
        circ(c + Vector2(-34.0, 8.0), 10.0, Color(0.98, 0.62, 0.62, 0.80))
        circ(c + Vector2(34.0, 8.0), 10.0, Color(0.98, 0.62, 0.62, 0.80))
        draw_arc(c + Vector2(0, 8.0), 26.0, PI * 0.18, PI * 0.82, 24, Color(0.20, 0.48, 0.22), 6.0, true)
        circ(c + Vector2(-8.0, -6.0), 3.5, Color(0.20, 0.48, 0.22))
        circ(c + Vector2(8.0, -6.0), 3.5, Color(0.20, 0.48, 0.22))
    elif animal == 4:
        var ear_l2: PackedVector2Array = PackedVector2Array([c + Vector2(-40.0, -22.0), c + Vector2(-36.0, -56.0), c + Vector2(-8.0, -36.0)])
        var ear_r2: PackedVector2Array = PackedVector2Array([c + Vector2(40.0, -22.0), c + Vector2(36.0, -56.0), c + Vector2(8.0, -36.0)])
        draw_colored_polygon(ear_l2, Color(0.55, 0.58, 0.66))
        draw_colored_polygon(ear_r2, Color(0.55, 0.58, 0.66))
        var inner_l: PackedVector2Array = PackedVector2Array([c + Vector2(-33.0, -28.0), c + Vector2(-31.0, -46.0), c + Vector2(-16.0, -34.0)])
        var inner_r: PackedVector2Array = PackedVector2Array([c + Vector2(33.0, -28.0), c + Vector2(31.0, -46.0), c + Vector2(16.0, -34.0)])
        draw_colored_polygon(inner_l, Color(0.98, 0.70, 0.76))
        draw_colored_polygon(inner_r, Color(0.98, 0.70, 0.76))
        circ(c + Vector2(0, 4.0), 46.0, Color(0.66, 0.69, 0.77))
        _eye(c + Vector2(-18.0, -6.0), 9.0)
        _eye(c + Vector2(18.0, -6.0), 9.0)
        var nose: PackedVector2Array = PackedVector2Array([c + Vector2(-8.0, 12.0), c + Vector2(8.0, 12.0), c + Vector2(0, 22.0)])
        draw_colored_polygon(nose, Color(0.94, 0.48, 0.56))
        draw_arc(c + Vector2(-8.0, 22.0), 9.0, PI * 0.1, PI * 0.9, 14, Color(0.30, 0.32, 0.40), 4.0, true)
        draw_arc(c + Vector2(8.0, 22.0), 9.0, PI * 0.1, PI * 0.9, 14, Color(0.30, 0.32, 0.40), 4.0, true)
        for k in range(3):
            var wy: float = 8.0 + float(k) * 9.0
            draw_line(c + Vector2(-24.0, wy), c + Vector2(-52.0, wy - 5.0), Color(0.92, 0.94, 0.97), 3.5)
            draw_line(c + Vector2(24.0, wy), c + Vector2(52.0, wy - 5.0), Color(0.92, 0.94, 0.97), 3.5)
        for k in range(3):
            draw_line(c + Vector2(-14.0 + float(k) * 14.0, -40.0), c + Vector2(-14.0 + float(k) * 14.0, -28.0), Color(0.45, 0.48, 0.56), 5.0)
    else:
        var tail: PackedVector2Array = PackedVector2Array([c + Vector2(28.0, 0), c + Vector2(58.0, -32.0), c + Vector2(58.0, 32.0)])
        draw_colored_polygon(tail, Color(0.98, 0.60, 0.28))
        _ellipse(c + Vector2(-8.0, 0), 50.0, 34.0, Color(0.30, 0.62, 0.90))
        var stripe1: PackedVector2Array = PackedVector2Array([c + Vector2(2.0, -30.0), c + Vector2(16.0, -24.0), c + Vector2(16.0, 24.0), c + Vector2(2.0, 30.0)])
        draw_colored_polygon(stripe1, Color(0.98, 0.78, 0.34))
        var fin: PackedVector2Array = PackedVector2Array([c + Vector2(-6.0, -28.0), c + Vector2(10.0, -48.0), c + Vector2(20.0, -24.0)])
        draw_colored_polygon(fin, Color(0.98, 0.60, 0.28))
        _eye(c + Vector2(-34.0, -8.0), 9.0)
        draw_arc(c + Vector2(-44.0, 8.0), 10.0, PI * -0.4, PI * 0.5, 16, Color(0.14, 0.36, 0.58), 5.0, true)
        circ(c + Vector2(-58.0, -34.0), 7.0, Color(0.75, 0.92, 0.98, 0.85))
        circ(c + Vector2(-46.0, -50.0), 5.0, Color(0.75, 0.92, 0.98, 0.70))

func _draw_card(i: int) -> void:
    var rect: Rect2 = _card_rect(i)
    var anim: float = float(flip_anim[i])
    if anim > 0.0:
        var squeeze: float = 1.0 - sin((0.28 - anim) / 0.28 * PI) * 0.55
        var w2: float = rect.size.x * squeeze
        rect = Rect2(rect.get_center().x - w2 * 0.5, rect.position.y, w2, rect.size.y)
    rr(Rect2(rect.position.x + 4.0, rect.position.y + 8.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.35), 18)
    if bool(matched[i]):
        var pulse: float = 0.55 + sin(time * 5.0 + float(i)) * 0.25
        rr(rect.grow(6.0), Color(0.98, 0.82, 0.40, pulse), 22)
    if bool(face_up[i]) or bool(matched[i]):
        rr(rect, Color(0.99, 0.97, 0.90), 18)
        rr_outline(rect, Color(0.85, 0.62, 0.24) if bool(matched[i]) else Color(0.55, 0.58, 0.52), 18, 5 if bool(matched[i]) else 3)
        circ(rect.get_center() + Vector2(0, -18.0), 62.0, Color(0.90, 0.95, 0.86))
        _draw_animal(rect.get_center() + Vector2(0, -16.0), int(deck[i]))
        txt(str(NAMES[int(deck[i])]), rect.get_center().x, rect.position.y + rect.size.y - 24.0, 30, Color(0.24, 0.32, 0.24), 140.0)
        if bool(matched[i]):
            circ(Vector2(rect.position.x + rect.size.x - 18.0, rect.position.y + 18.0), 17.0, Color(0.38, 0.82, 0.46))
            draw_line(Vector2(rect.position.x + rect.size.x - 27.0, rect.position.y + 18.0), Vector2(rect.position.x + rect.size.x - 21.0, rect.position.y + 26.0), Color.WHITE, 5.0)
            draw_line(Vector2(rect.position.x + rect.size.x - 21.0, rect.position.y + 26.0), Vector2(rect.position.x + rect.size.x - 9.0, rect.position.y + 10.0), Color.WHITE, 5.0)
    else:
        rr(rect, Color(0.14, 0.46, 0.42), 18)
        rr(rect.grow(-9.0), Color(0.18, 0.56, 0.50), 14)
        rr_outline(rect, Color(0.92, 0.96, 0.90), 18, 3)
        for k in range(4):
            for j in range(3):
                var lx: float = rect.position.x + 28.0 + float(j) * 47.0
                var ly: float = rect.position.y + 34.0 + float(k) * 44.0
                if lx < rect.position.x + rect.size.x - 16.0:
                    star(Vector2(lx, ly), 11.0, Color(1, 1, 1, 0.28))
        circ(rect.get_center() + Vector2(0, 10.0), 26.0, Color(0.98, 0.82, 0.44))
        circ(rect.get_center() + Vector2(-30.0, -22.0), 12.0, Color(0.98, 0.82, 0.44))
        circ(rect.get_center() + Vector2(-10.0, -32.0), 12.0, Color(0.98, 0.82, 0.44))
        circ(rect.get_center() + Vector2(12.0, -32.0), 12.0, Color(0.98, 0.82, 0.44))
        circ(rect.get_center() + Vector2(31.0, -20.0), 12.0, Color(0.98, 0.82, 0.44))
        txt("?", rect.get_center().x, rect.get_center().y + 24.0, 44, Color(0.30, 0.22, 0.08), 60.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.30, 0.55, 0.38), Color(0.12, 0.30, 0.22))
    for k in range(9):
        var tx: float = 24.0 + float(k) * 84.0
        var sway: float = sin(time * 1.4 + float(k) * 1.7) * 5.0
        var tree: PackedVector2Array = PackedVector2Array([Vector2(tx + sway, top_pad + 128.0), Vector2(tx - 30.0, top_pad + 196.0), Vector2(tx + 30.0, top_pad + 196.0)])
        draw_colored_polygon(tree, Color(0.10, 0.34, 0.22, 0.55))
    txt("FIND THE ANIMAL PAIRS", W * 0.5, top_pad + 58.0, 38, Color(0.99, 0.95, 0.80), W - 70.0)
    for k in range(PAIRS):
        var px: float = W * 0.5 + (float(k) - 2.5) * 74.0
        var done: bool = k < matched_pairs
        circ(Vector2(px, top_pad + 104.0), 24.0, Color(0.98, 0.78, 0.34) if done else Color(1, 1, 1, 0.20))
        if done:
            star(Vector2(px, top_pad + 104.0), 15.0, Color(0.45, 0.32, 0.08))
        else:
            txt("?", px, top_pad + 114.0, 30, Color(1, 1, 1, 0.65), 40.0)
    var bar: Rect2 = Rect2(70.0, top_pad + 140.0, W - 140.0, 26.0)
    rr(bar, Color(0, 0, 0, 0.32), 12)
    var fill_w: float = bar.size.x * clampf(float(flips) / float(MAX_FLIPS), 0.0, 1.0)
    if fill_w > 6.0:
        var fcol: Color = Color(0.90, 0.36, 0.30) if flips > 30 else Color(0.52, 0.90, 0.56)
        rr(Rect2(bar.position.x, bar.position.y, fill_w, bar.size.y), fcol, 12)
    rr_outline(bar, Color(1, 1, 1, 0.50), 12, 3)
    txt("FLIPS %d / %d" % [flips, MAX_FLIPS], W * 0.5, bar.get_center().y + 10.0, 24, Color.WHITE, 280.0)
    for i in range(12):
        _draw_card(i)
    var panel: Rect2 = Rect2(70.0, 1006.0, W - 140.0, 96.0)
    rr(Rect2(panel.position.x, panel.position.y + 7.0, panel.size.x, panel.size.y), Color(0, 0, 0, 0.32), 20)
    rr(panel, Color(0.10, 0.34, 0.26, 0.96), 20)
    rr_outline(panel, Color(0.98, 0.82, 0.44, 0.75), 20, 4)
    txt("PAIRS FOUND: %d OF %d" % [matched_pairs, PAIRS], W * 0.5, panel.position.y + 42.0, 34, Color(0.99, 0.93, 0.78), 520.0)
    txt("Fewer flips = bigger win bonus", W * 0.5, panel.position.y + 76.0, 26, Color(0.85, 0.96, 0.88), 520.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.07, 0.20, 0.15, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Tap two cards and remember every animal."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 100.0)

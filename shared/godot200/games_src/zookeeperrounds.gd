extends "res://scripts/game_base.gd"
## Zoo Keeper Rounds — portrait management-lite. Six animals, each
## with a hunger bar draining at its own pace. Tap an animal to
## select it, then tap one of four foods: MEAT, LEAVES, FISH or
## FRUIT. The right food earns points and refills the bar; the wrong
## food, or a bar that empties, is a strike. Feed correctly 12 times
## to win the rounds; 3 strikes ends the shift. A small diet hint
## sits in every pen, so it is about speed, not guessing.

const QUOTA: int = 12
const MAX_STRIKES: int = 3
const FOOD_NAMES: Array = ["MEAT", "LEAVES", "FISH", "FRUIT"]
const FOOD_COLS: Array = [
    Color(0.90, 0.42, 0.38), Color(0.42, 0.78, 0.40),
    Color(0.34, 0.62, 0.96), Color(0.98, 0.62, 0.28),
]
# name, diet index, seconds for a full hunger bar to drain, body colour
const ANIMAL_DEFS: Array = [
    ["LION", 0, 58.0, Color(0.92, 0.66, 0.30)],
    ["GIRAFFE", 1, 64.0, Color(0.96, 0.78, 0.38)],
    ["PENGUIN", 2, 52.0, Color(0.28, 0.34, 0.48)],
    ["MONKEY", 3, 48.0, Color(0.62, 0.42, 0.28)],
    ["ELEPHANT", 1, 70.0, Color(0.62, 0.66, 0.74)],
    ["SEAL", 2, 55.0, Color(0.55, 0.68, 0.80)],
]

var animals: Array = []  # {name, diet, drain, col, hunger, shake_t, happy_t}
var selected: int = -1
var fed_count: int = 0
var strikes: int = 0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Zoo Keeper Rounds",
        "tagline": "Feed every animal its favourite food!",
        "howto": ["Tap an animal, then tap its food below.",
            "Lion=MEAT, giraffe+elephant=LEAVES, penguin+seal=FISH.",
            "Monkey=FRUIT. Watch the hunger bars!",
            "Feed correctly 12 times. 3 strikes ends the shift."],
        "bg": Color(0.18, 0.40, 0.26), "accent": Color(0.99, 0.78, 0.35),
        "accent2": Color(0.55, 0.92, 0.60)}

func start_game() -> void:
    animals = []
    for i in range(ANIMAL_DEFS.size()):
        var def: Array = ANIMAL_DEFS[i]
        var col: Color = def[3]
        animals.append({"name": String(def[0]), "diet": int(def[1]),
            "drain": float(def[2]), "col": col,
            "hunger": rng.randf_range(0.62, 0.95),
            "shake_t": 0.0, "happy_t": 0.0})
    selected = -1
    fed_count = 0
    strikes = 0
    state = "play"
    particles = []
    msg = "Tap an animal, then tap its food!"
    msg_t = 3.4
    _update_hud()

func _pen_rect(i: int) -> Rect2:
    var pw: float = (W - 96.0) * 0.5
    var ph: float = (H - top_pad - 430.0) / 3.0
    var x: float = 36.0 + float(i % 2) * (pw + 24.0)
    var y: float = top_pad + 22.0 + float(i / 2) * (ph + 18.0)
    return Rect2(x, y, pw, ph)

func _food_rect(i: int) -> Rect2:
    var bw: float = (W - 72.0 - 54.0) / 4.0
    return Rect2(36.0 + float(i) * (bw + 18.0), H - 252.0, bw, 128.0)

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("FED %d/%d   STRIKES %d/%d" % [fed_count, QUOTA,
            strikes, MAX_STRIKES])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-190, 190),
            rng.randf_range(-320, -80)), "t": 0.0, "col": col})

func _strike(reason: String) -> void:
    strikes += 1
    _sfx("bad", 0.9)
    msg = reason + "  Strikes %d/%d" % [strikes, MAX_STRIKES]
    msg_t = 2.8
    _update_hud()
    if strikes >= MAX_STRIKES and state == "play":
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "SHIFT OVER - %d ANIMALS FED" % fed_count)

func select_animal(i: int) -> bool:
    if state != "play" or i < 0 or i >= animals.size():
        return false
    selected = i
    var a: Dictionary = animals[i]
    _sfx("tap", 1.05)
    msg = "%s selected - it eats %s!" % [String(a["name"]),
        String(FOOD_NAMES[int(a["diet"])])]
    msg_t = 2.0
    return true

func feed_food(food_i: int) -> bool:
    if state != "play" or food_i < 0 or food_i > 3:
        return false
    if selected < 0:
        msg = "Tap an animal first, then its food!"
        msg_t = 2.0
        _sfx("ui", 0.75)
        return false
    var a: Dictionary = animals[selected]
    var rect: Rect2 = _pen_rect(selected)
    if int(a["diet"]) == food_i:
        a["hunger"] = 1.0
        a["happy_t"] = 1.2
        animals[selected] = a
        fed_count += 1
        if ctx != null:
            ctx.add_score(100)
        _burst(rect.get_center() + Vector2(0, -30), Color(0.99, 0.72, 0.80), 18)
        _burst(rect.get_center() + Vector2(0, -30), Color(0.55, 0.98, 0.60), 12)
        _sfx("coin", 1.0 + float(mini(fed_count, 8)) * 0.04)
        msg = "%s loves the %s! +%d" % [String(a["name"]),
            String(FOOD_NAMES[food_i]), 100]
        msg_t = 2.2
        selected = -1
        _update_hud()
        if fed_count >= QUOTA:
            state = "over"
            _sfx("win")
            if ctx != null:
                ctx.add_score(300)
                ctx.end_game(true, "ROUNDS COMPLETE - EVERYONE FED!")
        return true
    a["shake_t"] = 0.7
    animals[selected] = a
    _burst(rect.get_center(), Color(0.96, 0.42, 0.36), 12)
    _strike("%s does not eat %s!" % [String(a["name"]),
        String(FOOD_NAMES[food_i])])
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if state == "play":
        var speed_up: float = 1.0 + float(fed_count) * 0.035
        for i in range(animals.size()):
            var a: Dictionary = animals[i]
            if float(a["shake_t"]) > 0.0:
                a["shake_t"] = float(a["shake_t"]) - delta
            if float(a["happy_t"]) > 0.0:
                a["happy_t"] = float(a["happy_t"]) - delta
            a["hunger"] = float(a["hunger"]) - delta * speed_up / float(a["drain"])
            if float(a["hunger"]) <= 0.0:
                a["hunger"] = 0.5
                a["shake_t"] = 0.7
                animals[i] = a
                _strike("%s went hungry!" % String(a["name"]))
                if state != "play":
                    break
            else:
                animals[i] = a
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 520.0 * delta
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
    if is_press(event):
        var p: Vector2 = press_pos(event)
        for i in range(animals.size()):
            if _pen_rect(i).grow(6.0).has_point(p):
                select_animal(i)
                return
        for i in range(4):
            if _food_rect(i).grow(8.0).has_point(p):
                feed_food(i)
                return

func smoke_exercise() -> Dictionary:
    var before: int = fed_count
    var picked_ok: bool = select_animal(0)
    var a: Dictionary = animals[0]
    var fed_ok: bool = feed_food(int(a["diet"]))
    return {"ok": picked_ok and fed_ok and fed_count > before,
        "fed": fed_count, "strikes": strikes}

func _draw_food_icon(i: int, center: Vector2, scale: float) -> void:
    if i == 0:
        # meat drumstick
        circ(center + Vector2(-8, -10) * scale, 24.0 * scale, Color(0.88, 0.38, 0.34))
        circ(center + Vector2(-16, -18) * scale, 12.0 * scale, Color(0.96, 0.55, 0.48))
        draw_line(center + Vector2(6, 4) * scale, center + Vector2(24, 22) * scale,
            Color(0.97, 0.94, 0.88), 11.0 * scale)
        circ(center + Vector2(28, 18) * scale, 9.0 * scale, Color(0.97, 0.94, 0.88))
        circ(center + Vector2(20, 28) * scale, 9.0 * scale, Color(0.97, 0.94, 0.88))
    elif i == 1:
        # leafy bunch
        for k in range(3):
            var ang: float = -0.7 + float(k) * 0.7
            var tip: Vector2 = center + Vector2(sin(ang), -cos(ang)) * 34.0 * scale
            var leaf: PackedVector2Array = PackedVector2Array([
                center + Vector2(0, 22) * scale,
                center + Vector2(cos(ang), sin(ang)) * 20.0 * scale, tip,
                center - Vector2(cos(ang), sin(ang)) * 20.0 * scale])
            draw_colored_polygon(leaf, Color(0.40, 0.80, 0.40))
        draw_line(center + Vector2(0, 26) * scale, center + Vector2(0, -6) * scale,
            Color(0.28, 0.60, 0.30), 6.0 * scale)
    elif i == 2:
        # fish
        var body: PackedVector2Array = PackedVector2Array([
            center + Vector2(-34, 0) * scale, center + Vector2(-6, -20) * scale,
            center + Vector2(22, -8) * scale, center + Vector2(22, 8) * scale,
            center + Vector2(-6, 20) * scale])
        draw_colored_polygon(body, Color(0.55, 0.78, 0.98))
        var tail: PackedVector2Array = PackedVector2Array([
            center + Vector2(20, 0) * scale, center + Vector2(40, -20) * scale,
            center + Vector2(40, 20) * scale])
        draw_colored_polygon(tail, Color(0.38, 0.64, 0.94))
        circ(center + Vector2(-20, -5) * scale, 5.0 * scale, Color(0.12, 0.20, 0.34))
        draw_arc(center + Vector2(-2, 0) * scale, 13.0 * scale, -1.1, 1.1, 18,
            Color(0.38, 0.64, 0.94), 4.0 * scale, true)
    else:
        # apple
        circ(center + Vector2(-13, 4) * scale, 20.0 * scale, Color(0.92, 0.32, 0.30))
        circ(center + Vector2(13, 4) * scale, 20.0 * scale, Color(0.92, 0.32, 0.30))
        circ(center + Vector2(0, 16) * scale, 19.0 * scale, Color(0.88, 0.28, 0.26))
        draw_line(center + Vector2(0, -12) * scale, center + Vector2(5, -30) * scale,
            Color(0.45, 0.32, 0.18), 6.0 * scale)
        var leaf2: PackedVector2Array = PackedVector2Array([
            center + Vector2(5, -28) * scale, center + Vector2(30, -36) * scale,
            center + Vector2(24, -14) * scale])
        draw_colored_polygon(leaf2, Color(0.42, 0.82, 0.42))
        circ(center + Vector2(-14, -4) * scale, 6.0 * scale, Color(1, 1, 1, 0.65))

func _draw_face(i: int, center: Vector2, col: Color, happy: bool) -> void:
    var bob: float = sin(time * 2.6 + float(i) * 1.9) * 3.0
    if happy:
        bob -= absf(sin(time * 10.0)) * 9.0
    var c: Vector2 = center + Vector2(0, bob)
    if i == 0:
        # lion: big mane
        for k in range(10):
            var ang: float = float(k) * TAU / 10.0
            circ(c + Vector2(cos(ang), sin(ang)) * 46.0, 24.0, Color(0.78, 0.44, 0.18))
        circ(c, 44, col)
        circ(c + Vector2(-30, -34), 13, col)
        circ(c + Vector2(30, -34), 13, col)
        circ(c + Vector2(0, 16), 22, Color(0.98, 0.86, 0.62))
    elif i == 1:
        # giraffe: long neck, ossicones, spots
        rr(Rect2(c.x - 17, c.y + 18, 34, 62), col, 14)
        circ(c + Vector2(-8, 48), 9, Color(0.78, 0.50, 0.24))
        circ(c + Vector2(9, 68), 8, Color(0.78, 0.50, 0.24))
        circ(c, 40, col)
        draw_line(c + Vector2(-20, -34), c + Vector2(-26, -58), col, 9.0)
        draw_line(c + Vector2(20, -34), c + Vector2(26, -58), col, 9.0)
        circ(c + Vector2(-27, -60), 10, Color(0.78, 0.50, 0.24))
        circ(c + Vector2(27, -60), 10, Color(0.78, 0.50, 0.24))
        circ(c + Vector2(-42, -16), 13, col)
        circ(c + Vector2(42, -16), 13, col)
        circ(c + Vector2(0, 18), 21, Color(0.99, 0.90, 0.70))
        circ(c + Vector2(-26, -14), 8, Color(0.78, 0.50, 0.24))
        circ(c + Vector2(28, -22), 7, Color(0.78, 0.50, 0.24))
    elif i == 2:
        # penguin: dark body, white belly, beak
        circ(c + Vector2(0, 8), 48, col)
        circ(c + Vector2(0, 22), 33, Color(0.97, 0.97, 0.96))
        circ(c + Vector2(-46, 22), 15, col)
        circ(c + Vector2(46, 22), 15, col)
        var beak: PackedVector2Array = PackedVector2Array([
            c + Vector2(-11, 2), c + Vector2(11, 2), c + Vector2(0, 17)])
        draw_colored_polygon(beak, Color(0.98, 0.62, 0.24))
    elif i == 3:
        # monkey: round ears, tan face
        circ(c + Vector2(-46, -6), 19, col)
        circ(c + Vector2(46, -6), 19, col)
        circ(c + Vector2(-46, -6), 10, Color(0.92, 0.72, 0.52))
        circ(c + Vector2(46, -6), 10, Color(0.92, 0.72, 0.52))
        circ(c, 44, col)
        circ(c + Vector2(0, 6), 33, Color(0.94, 0.76, 0.56))
        circ(c + Vector2(0, 22), 18, Color(0.97, 0.84, 0.66))
    elif i == 4:
        # elephant: big ears, trunk
        circ(c + Vector2(-48, 0), 30, Color(0.55, 0.59, 0.68))
        circ(c + Vector2(48, 0), 30, Color(0.55, 0.59, 0.68))
        circ(c + Vector2(-48, 0), 19, Color(0.92, 0.74, 0.76))
        circ(c + Vector2(48, 0), 19, Color(0.92, 0.74, 0.76))
        circ(c, 44, col)
        draw_arc(c + Vector2(0, 26), 17.0, 0.0, PI, 24, col, 17.0, true)
        circ(c + Vector2(17, 42), 9, col)
    else:
        # seal: whiskers, flippers
        circ(c + Vector2(-50, 34), 16, Color(0.46, 0.58, 0.70))
        circ(c + Vector2(50, 34), 16, Color(0.46, 0.58, 0.70))
        circ(c, 44, col)
        circ(c + Vector2(0, 18), 22, Color(0.86, 0.90, 0.94))
        for s1 in [-1.0, 1.0]:
            var side: float = s1
            for k in range(3):
                draw_line(c + Vector2(side * 12.0, 14.0 + float(k) * 5.0),
                    c + Vector2(side * 44.0, 6.0 + float(k) * 9.0),
                    Color(0.94, 0.96, 0.98), 3.0)
    # eyes + mouth (penguin eyes sit higher on the dark head)
    var eye_y: float = -16.0 if i == 2 else -8.0
    if happy:
        draw_arc(c + Vector2(-17, eye_y + 4), 8.0, PI, TAU, 16,
            Color(0.16, 0.12, 0.10), 4.5, true)
        draw_arc(c + Vector2(17, eye_y + 4), 8.0, PI, TAU, 16,
            Color(0.16, 0.12, 0.10), 4.5, true)
        draw_arc(c + Vector2(0, 12), 13.0, 0.1 * PI, 0.9 * PI, 20,
            Color(0.16, 0.12, 0.10), 4.5, true)
    else:
        circ(c + Vector2(-17, eye_y), 6.0, Color(0.16, 0.12, 0.10))
        circ(c + Vector2(17, eye_y), 6.0, Color(0.16, 0.12, 0.10))
        circ(c + Vector2(-15, eye_y - 2), 2.2, Color.WHITE)
        circ(c + Vector2(19, eye_y - 2), 2.2, Color.WHITE)
        if i != 2 and i != 4:
            draw_arc(c + Vector2(0, 10), 11.0, 0.15 * PI, 0.85 * PI, 18,
                Color(0.30, 0.20, 0.14), 4.0, true)
    # rosy cheeks
    circ(c + Vector2(-30, 8), 8, Color(0.99, 0.66, 0.66, 0.55))
    circ(c + Vector2(30, 8), 8, Color(0.99, 0.66, 0.66, 0.55))
    if happy:
        star(c + Vector2(52, -48), 13, Color(0.99, 0.72, 0.80))
        star(c + Vector2(-54, -36), 10, Color(0.99, 0.85, 0.40))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.52, 0.80, 0.55), Color(0.34, 0.64, 0.40))
    # pens
    for i in range(animals.size()):
        var a: Dictionary = animals[i]
        var rect: Rect2 = _pen_rect(i)
        var shake: float = sin(time * 42.0) * 5.0 if float(a["shake_t"]) > 0.0 else 0.0
        var draw_rect: Rect2 = Rect2(rect.position.x + shake, rect.position.y,
            rect.size.x, rect.size.y)
        rr(Rect2(draw_rect.position.x, draw_rect.position.y + 6,
            draw_rect.size.x, draw_rect.size.y), Color(0, 0, 0, 0.22), 20)
        rr(draw_rect, Color(0.94, 0.88, 0.72), 20)
        rr(Rect2(draw_rect.position.x + 10, draw_rect.position.y + draw_rect.size.y - 58,
            draw_rect.size.x - 20, 48), Color(0.58, 0.82, 0.50), 14)
        # fence rails
        for k in range(5):
            var fx: float = draw_rect.position.x + 22.0 + float(k) * (draw_rect.size.x - 44.0) / 4.0
            rr(Rect2(fx - 5, draw_rect.position.y + draw_rect.size.y - 66, 10, 58),
                Color(0.62, 0.44, 0.26), 4)
        rr(Rect2(draw_rect.position.x + 12, draw_rect.position.y + draw_rect.size.y - 52,
            draw_rect.size.x - 24, 9), Color(0.70, 0.50, 0.30), 4)
        if i == selected:
            var pulse: float = 0.65 + sin(time * 6.0) * 0.30
            rr_outline(draw_rect.grow(4.0), Color(0.99, 0.85, 0.35, pulse), 22, 6)
        else:
            rr_outline(draw_rect, Color(0.55, 0.42, 0.26), 20, 3)
        var col: Color = a["col"]
        var face_center: Vector2 = Vector2(draw_rect.get_center().x,
            draw_rect.position.y + draw_rect.size.y * 0.44)
        _draw_face(i, face_center, col, float(a["happy_t"]) > 0.0)
        txt(String(a["name"]), draw_rect.get_center().x,
            draw_rect.position.y + 36, 30, Color(0.30, 0.22, 0.14),
            draw_rect.size.x - 20.0)
        # small diet hint, top corner of the pen
        var hint: Vector2 = Vector2(draw_rect.position.x + 40,
            draw_rect.position.y + 42)
        circ(hint, 27, Color(1, 1, 1, 0.92))
        ring(hint, 27, Color(0.55, 0.42, 0.26), 3.0)
        _draw_food_icon(int(a["diet"]), hint, 0.52)
        # hunger bar
        var hunger: float = clampf(float(a["hunger"]), 0.0, 1.0)
        var bar: Rect2 = Rect2(draw_rect.position.x + 22,
            draw_rect.position.y + draw_rect.size.y - 34,
            draw_rect.size.x - 44, 20)
        rr(bar, Color(0, 0, 0, 0.35), 9)
        var hcol: Color = Color(0.45, 0.90, 0.52)
        if hunger < 0.28:
            hcol = Color(0.95, 0.42, 0.36) if int(time * 4.0) % 2 == 0 \
                else Color(0.98, 0.62, 0.30)
        elif hunger < 0.55:
            hcol = Color(0.98, 0.78, 0.32)
        if hunger > 0.01:
            rr(Rect2(bar.position.x, bar.position.y, bar.size.x * hunger,
                bar.size.y), hcol, 9)
        txt("HUNGER", draw_rect.get_center().x,
            draw_rect.position.y + draw_rect.size.y - 44, 19,
            Color(0.30, 0.42, 0.24), 140)
    txt("CHOOSE A FOOD", W * 0.5, H - 282, 30, Color(0.16, 0.38, 0.20), 420)
    # food buttons
    for i in range(4):
        var rect2: Rect2 = _food_rect(i)
        var col2: Color = FOOD_COLS[i]
        var dim: bool = selected < 0
        var body: Color = Color(col2.r, col2.g, col2.b, 0.62) if dim else col2
        rr(Rect2(rect2.position.x, rect2.position.y + 6, rect2.size.x, rect2.size.y),
            Color(0, 0, 0, 0.28), 20)
        rr(rect2, body, 20)
        rr_outline(rect2, Color(1, 1, 1, 0.85), 20, 4)
        circ(Vector2(rect2.get_center().x, rect2.position.y + 46), 36,
            Color(1, 1, 1, 0.92))
        _draw_food_icon(i, Vector2(rect2.get_center().x, rect2.position.y + 46), 0.82)
        txt(String(FOOD_NAMES[i]), rect2.get_center().x,
            rect2.position.y + 112, 30, Color.WHITE, rect2.size.x - 8.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36, H - 108, W - 72, 58)
    rr(pill, Color(0.12, 0.34, 0.18, 0.95), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Tap an animal, then tap its favourite food."
    txt(line, W * 0.5, H - 70, 26, Color.WHITE, W - 100.0)

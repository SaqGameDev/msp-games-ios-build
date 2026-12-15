extends "res://scripts/game_base.gd"
## Potion Mixing Ratios — landscape ratio puzzle. Each recipe gives
## a ratio for MOONWATER, EMBER and STARPARTAL plus a batch size, so
## the target parts per ingredient are ratio x batch. Tap a flask to
## pour one part into the cauldron; the liquid colour blends as you
## pour. BREW with the exact parts to finish the potion. A wrong
## brew is a strike and empties the cauldron; EMPTY pours it away
## with no strike. Brew 6 potions to win; 3 strikes loses.

const QUOTA: int = 6
const MAX_STRIKES: int = 3
const ING_NAMES: Array = ["MOONWATER", "EMBER", "STARPARTAL"]
const ING_COLS: Array = [ Color(0.36, 0.66, 0.98), Color(0.98, 0.52, 0.26), Color(0.72, 0.48, 0.98), ]
const RATIOS: Array = [ [2, 1, 3], [1, 2, 2], [3, 1, 1], [1, 3, 2], [2, 3, 1], [3, 2, 1], [1, 1, 2], [2, 2, 3], ]
const POTION_NAMES: Array = ["Glow Tonic", "Dragon Breath", "Moon Dream",
    "Star Sparkle", "Ember Fizz", "Wizard's Mist", "Crystal Calm",
    "Phoenix Pop"]

var ratio: Array = [2, 1, 3]
var batch: int = 1
var targets: Array = [2, 1, 3]
var counts: Array = [0, 0, 0]
var potion_name: String = ""
var brewed: int = 0
var strikes: int = 0
var shake_t: float = 0.0
var brew_flash_t: float = 0.0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Potion Mixing Ratios", "tagline": "Pour the exact parts, then brew!",
        "howto": ["Read the ratio and the batch size.", "Target parts = ratio number x batch.",
            "Tap a flask to pour 1 part into the cauldron.",
            "BREW exact to win a potion. 6 potions wins, 3 strikes loses."],
        "bg": Color(0.22, 0.16, 0.38), "accent": Color(0.72, 0.55, 0.98),
        "accent2": Color(0.55, 0.95, 0.80)}

func start_game() -> void:
    brewed = 0
    strikes = 0
    shake_t = 0.0
    brew_flash_t = 0.0
    state = "play"
    particles = []
    _next_recipe()
    msg = "Pour each ingredient to its target, then BREW!"
    msg_t = 3.4
    _update_hud()

func _next_recipe() -> void:
    counts = [0, 0, 0]
    var picked: Array = RATIOS[rng.randi_range(0, RATIOS.size() - 1)]
    ratio = [int(picked[0]), int(picked[1]), int(picked[2])]
    var ratio_total: int = int(ratio[0]) + int(ratio[1]) + int(ratio[2])
    batch = rng.randi_range(1, 3)
    if ratio_total * batch > 15:
        batch = 2
    targets = [int(ratio[0]) * batch, int(ratio[1]) * batch, int(ratio[2]) * batch]
    potion_name = String(POTION_NAMES[rng.randi_range(0, POTION_NAMES.size() - 1)])

func _recipe_rect() -> Rect2:
    return Rect2(40.0, top_pad + 20.0, 716.0, 168.0)

func _flask_rect(i: int) -> Rect2:
    var fw: float = (716.0 - 40.0) / 3.0
    return Rect2(40.0 + float(i) * (fw + 20.0), top_pad + 212.0, fw, 268.0)

func _cauldron_center() -> Vector2:
    return Vector2(1012.0, top_pad + 268.0)

func _brew_rect() -> Rect2:
    return Rect2(812.0, H - 158.0, 248.0, 92.0)

func _empty_rect() -> Rect2:
    return Rect2(1080.0, H - 158.0, 160.0, 92.0)

func _total_poured() -> int:
    return int(counts[0]) + int(counts[1]) + int(counts[2])

func _total_target() -> int:
    return int(targets[0]) + int(targets[1]) + int(targets[2])

func _is_exact() -> bool:
    return int(counts[0]) == int(targets[0]) and int(counts[1]) == int(targets[1]) and int(counts[2]) == int(targets[2])

func _blend_colour() -> Color:
    var total: int = _total_poured()
    if total == 0:
        return Color(0.42, 0.40, 0.48)
    var r: float = 0.0
    var g: float = 0.0
    var b: float = 0.0
    for i in range(3):
        var col: Color = ING_COLS[i]
        var w: float = float(counts[i]) / float(total)
        r += col.r * w
        g += col.g * w
        b += col.b * w
    return Color(r, g, b)

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("BREWED %d/%d   STRIKES %d/%d" % [brewed, QUOTA, strikes, MAX_STRIKES])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-190, 190),
            rng.randf_range(-330, -90)), "t": 0.0, "col": col})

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
            ctx.end_game(false, "CAULDRON CRACKED - %d POTIONS BREWED" % brewed)

func pour(i: int) -> bool:
    if state != "play" or i < 0 or i > 2:
        return false
    counts[i] = int(counts[i]) + 1
    var col: Color = ING_COLS[i]
    _burst(_cauldron_center() + Vector2(0, -86), col, 10)
    _sfx("tap", 0.95 + float(i) * 0.10)
    if int(counts[i]) > int(targets[i]):
        msg = "Too much %s! EMPTY the cauldron to restart this mix." % String(ING_NAMES[i])
    elif _is_exact():
        msg = "Exact parts! Tap BREW!"
        _sfx("coin", 1.15)
    else:
        msg = "%s: %d of %d parts poured." % [String(ING_NAMES[i]), int(counts[i]), int(targets[i])]
    msg_t = 2.2
    return true

func empty_cauldron() -> bool:
    if state != "play" or _total_poured() == 0:
        return false
    counts = [0, 0, 0]
    _sfx("ui", 0.85)
    msg = "Cauldron emptied - no strike. Pour again."
    msg_t = 2.0
    return true

func brew() -> bool:
    if state != "play":
        return false
    if _is_exact():
        brewed += 1
        brew_flash_t = 1.0
        _burst(_cauldron_center() + Vector2(0, -110), _blend_colour(), 22)
        _burst(_cauldron_center() + Vector2(0, -110), Color(0.99, 0.88, 0.45), 14)
        if ctx != null:
            ctx.add_score(150)
        _sfx("coin", 1.0 + float(mini(brewed, 6)) * 0.06)
        msg = "%s brewed perfectly! %d of %d. +150" % [potion_name, brewed, QUOTA]
        msg_t = 2.4
        _update_hud()
        if brewed >= QUOTA:
            state = "over"
            _sfx("win")
            if ctx != null:
                ctx.add_score(300)
                ctx.end_game(true, "MASTER ALCHEMIST - ALL POTIONS BREWED!")
            return true
        _next_recipe()
        return true
    shake_t = 0.7
    counts = [0, 0, 0]
    _burst(_cauldron_center() + Vector2(0, -86), Color(0.55, 0.85, 0.45), 16)
    _strike("Wrong mix - it fizzled and the cauldron emptied!")
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if shake_t > 0.0:
        shake_t -= delta
    if brew_flash_t > 0.0:
        brew_flash_t -= delta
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
        for i in range(3):
            if _flask_rect(i).grow(7.0).has_point(p):
                pour(i)
                return
        if _brew_rect().grow(7.0).has_point(p):
            brew()
            return
        if _empty_rect().grow(7.0).has_point(p):
            empty_cauldron()
            return

func smoke_exercise() -> Dictionary:
    var needed: int = 0
    for i in range(3):
        if int(counts[i]) < int(targets[i]):
            needed = i
            break
    var before: int = int(counts[needed])
    var ok_pour: bool = pour(needed)
    return {"ok": ok_pour and int(counts[needed]) > before, "ingredient": needed, "count": int(counts[needed])}

func _draw_recipe() -> void:
    var rect: Rect2 = _recipe_rect()
    rr(Rect2(rect.position.x, rect.position.y + 7, rect.size.x, rect.size.y), Color(0, 0, 0, 0.35), 20)
    rr(rect, Color(0.96, 0.90, 0.76), 20)
    rr_outline(rect, Color(0.62, 0.48, 0.30), 20, 4)
    txt("RECIPE: %s" % potion_name, rect.get_center().x,
        rect.position.y + 42, 34, Color(0.36, 0.24, 0.44), rect.size.x - 40.0)
    txt("Ratio  %d : %d : %d      Batch  x%d" % [int(ratio[0]), int(ratio[1]),
        int(ratio[2]), batch], rect.get_center().x, rect.position.y + 88, 36,
        Color(0.30, 0.22, 0.38), rect.size.x - 40.0)
    for i in range(3):
        var cx: float = rect.position.x + rect.size.x * (0.20 + 0.30 * float(i))
        var col: Color = ING_COLS[i]
        circ(Vector2(cx - 88, rect.position.y + 128), 15, col)
        ring(Vector2(cx - 88, rect.position.y + 128), 15, Color(0.40, 0.32, 0.48), 3.0)
        txt("%d x %d = %d parts" % [int(ratio[i]), batch, int(targets[i])],
            cx + 22, rect.position.y + 138, 27, Color(0.36, 0.28, 0.44), 230)

func _draw_flask(i: int) -> void:
    var rect: Rect2 = _flask_rect(i)
    var col: Color = ING_COLS[i]
    var have: int = int(counts[i])
    var need: int = int(targets[i])
    rr(Rect2(rect.position.x, rect.position.y + 7, rect.size.x, rect.size.y), Color(0, 0, 0, 0.35), 20)
    rr(rect, Color(0.30, 0.24, 0.48), 20)
    var edge: Color = Color(0.62, 0.54, 0.86)
    if have == need:
        edge = Color(0.50, 0.95, 0.58)
    elif have > need:
        edge = Color(0.97, 0.48, 0.42)
    rr_outline(rect, edge, 20, 5 if have >= need else 3)
    var cx: float = rect.get_center().x
    var bob: float = sin(time * 2.2 + float(i) * 1.8) * 3.0
    # flask body: neck, shoulders, round belly with liquid
    var belly: Vector2 = Vector2(cx, rect.position.y + 128 + bob)
    rr(Rect2(cx - 17, rect.position.y + 30 + bob, 34, 62), Color(0.88, 0.92, 0.98, 0.85), 10)
    rr(Rect2(cx - 23, rect.position.y + 22 + bob, 46, 18), Color(0.72, 0.52, 0.34), 7)
    circ(belly, 62, Color(0.88, 0.92, 0.98, 0.85))
    var liquid_r: float = 52.0
    var liquid: PackedVector2Array = PackedVector2Array()
    for k in range(17):
        var ang: float = PI * float(k) / 16.0
        liquid.append(belly + Vector2(cos(ang) * liquid_r, sin(ang) * liquid_r + 6.0))
    draw_colored_polygon(liquid, col)
    rr(Rect2(belly.x - liquid_r, belly.y + 2, liquid_r * 2.0, 10), col, 5)
    for k in range(4):
        var bx: float = belly.x - 30.0 + float(k) * 20.0
        var by: float = belly.y + 34.0 - float((int(time * 22.0) + k * 13) % 26)
        circ(Vector2(bx, by), 5.0, Color(1, 1, 1, 0.65))
    circ(belly + Vector2(-34, -30), 10, Color(1, 1, 1, 0.55))
    if i == 0:
        circ(belly + Vector2(0, 30), 15, Color(0.95, 0.97, 1.0))
        circ(belly + Vector2(9, 24), 12, col)
    elif i == 1:
        var flame: PackedVector2Array = PackedVector2Array([ belly + Vector2(0, 8), belly + Vector2(15, 34),
            belly + Vector2(0, 48), belly + Vector2(-15, 34)])
        draw_colored_polygon(flame, Color(0.99, 0.82, 0.36))
    else:
        star(belly + Vector2(0, 30), 17, Color(0.99, 0.92, 0.55))
    txt(String(ING_NAMES[i]), cx, rect.position.y + rect.size.y - 52, 27, Color.WHITE, rect.size.x - 14.0)
    var status: String = "%d / %d parts" % [have, need]
    var scol: Color = Color(0.86, 0.82, 0.98)
    if have == need:
        status = "%d / %d DONE" % [have, need]
        scol = Color(0.62, 0.98, 0.68)
    elif have > need:
        status = "%d / %d OVER" % [have, need]
        scol = Color(0.99, 0.62, 0.55)
    txt(status, cx, rect.position.y + rect.size.y - 16, 27, scol, rect.size.x - 14.0)

func _ellipse_points(center: Vector2, rx: float, ry: float) -> PackedVector2Array:
    var pts: PackedVector2Array = PackedVector2Array()
    for k in range(28):
        var ang: float = float(k) * TAU / 28.0
        pts.append(center + Vector2(cos(ang) * rx, sin(ang) * ry))
    return pts

func _draw_cauldron() -> void:
    var shake: float = sin(time * 42.0) * 5.0 if shake_t > 0.0 else 0.0
    var c: Vector2 = _cauldron_center() + Vector2(shake, 0)
    txt("CAULDRON", c.x, top_pad + 52, 32, Color(0.92, 0.86, 0.99), 380)
    txt("%d of %d parts in" % [_total_poured(), _total_target()], c.x, top_pad + 88, 27, Color(0.78, 0.72, 0.94), 380)
    # steam curls
    for k in range(3):
        var sx: float = c.x - 70.0 + float(k) * 70.0
        var rise: float = float((int(time * 30.0) + k * 21) % 46)
        circ(Vector2(sx + sin(time * 2.6 + float(k)) * 8.0, c.y - 128.0 - rise),
            13.0 + rise * 0.22, Color(1, 1, 1, 0.16 - rise * 0.002))
    # fire under the pot
    for k in range(5):
        var fx: float = c.x - 84.0 + float(k) * 42.0
        var flick: float = sin(time * 11.0 + float(k) * 1.7) * 8.0
        var flame: PackedVector2Array = PackedVector2Array([ Vector2(fx - 20, c.y + 168), Vector2(fx + 20, c.y + 168),
            Vector2(fx, c.y + 104 + flick)])
        draw_colored_polygon(flame, Color(0.97, 0.55, 0.24))
        var inner: PackedVector2Array = PackedVector2Array([ Vector2(fx - 10, c.y + 168), Vector2(fx + 10, c.y + 168),
            Vector2(fx, c.y + 128 + flick)])
        draw_colored_polygon(inner, Color(0.99, 0.82, 0.36))
    draw_line(c + Vector2(-104, 172), c + Vector2(104, 172), Color(0.42, 0.28, 0.18), 16.0)
    # pot body
    var body: PackedVector2Array = PackedVector2Array()
    for k in range(21):
        var ang: float = PI * float(k) / 20.0
        body.append(c + Vector2(cos(ang) * 148.0, sin(ang) * 128.0 - 42.0))
    draw_colored_polygon(body, Color(0.24, 0.22, 0.32))
    draw_colored_polygon(_ellipse_points(c + Vector2(0, -42), 148, 40), Color(0.34, 0.32, 0.44))
    var blend: Color = _blend_colour()
    if brew_flash_t > 0.0:
        blend = Color(minf(blend.r + 0.30, 1.0), minf(blend.g + 0.30, 1.0), minf(blend.b + 0.30, 1.0))
    var fill: float = clampf(float(_total_poured()) / float(maxi(_total_target(), 1)), 0.0, 1.0)
    var liquid_rx: float = 62.0 + 72.0 * fill
    draw_colored_polygon(_ellipse_points(c + Vector2(0, -42), liquid_rx, 14.0 + 18.0 * fill), blend)
    for k in range(6):
        var bx: float = c.x - 84.0 + float(k) * 34.0
        var by: float = c.y - 48.0 + sin(time * 3.4 + float(k) * 1.9) * 7.0
        circ(Vector2(bx, by), 7.0 + float(k % 3) * 3.0, Color(1, 1, 1, 0.45))
    # rim, handles, legs, rivets
    draw_arc(c + Vector2(0, -42), 148.0, 0.0, PI, 40, Color(0.52, 0.50, 0.64), 7.0, true)
    draw_arc(c + Vector2(-150, 6), 30.0, PI * 0.5, PI * 1.5, 22, Color(0.40, 0.38, 0.52), 10.0, true)
    draw_arc(c + Vector2(150, 6), 30.0, -PI * 0.5, PI * 0.5, 22, Color(0.40, 0.38, 0.52), 10.0, true)
    for k in range(5):
        var rx: float = c.x - 96.0 + float(k) * 48.0
        circ(Vector2(rx, c.y + 44.0 + absf(float(k) - 2.0) * 10.0), 6, Color(0.62, 0.60, 0.74))
    rr(Rect2(c.x - 92, c.y + 82, 24, 34), Color(0.20, 0.18, 0.28), 8)
    rr(Rect2(c.x + 68, c.y + 82, 24, 34), Color(0.20, 0.18, 0.28), 8)
    if _is_exact():
        star(c + Vector2(126, -118), 20, Color(0.99, 0.88, 0.45))
        star(c + Vector2(-130, -96), 15, Color(0.99, 0.88, 0.45))
        txt("READY!", c.x, c.y - 150, 34, Color(0.62, 0.98, 0.68), 300)

func _draw_buttons() -> void:
    var brew_r: Rect2 = _brew_rect()
    var body: Color = Color(0.56, 0.42, 0.92)
    if _is_exact() and int(time * 4.0) % 2 == 0:
        body = Color(0.42, 0.86, 0.50)
    rr(Rect2(brew_r.position.x, brew_r.position.y + 6, brew_r.size.x, brew_r.size.y), Color(0, 0, 0, 0.35), 20)
    rr(brew_r, body, 20)
    rr_outline(brew_r, Color(1, 1, 1, 0.92), 20, 4)
    txt("BREW", brew_r.get_center().x, brew_r.get_center().y + 4, 44, Color.WHITE, brew_r.size.x - 24.0)
    txt("exact parts only!", brew_r.get_center().x, brew_r.get_center().y + 38, 24, Color(1, 1, 1, 0.92),
        brew_r.size.x - 24.0)
    var empty_r: Rect2 = _empty_rect()
    rr(Rect2(empty_r.position.x, empty_r.position.y + 6, empty_r.size.x, empty_r.size.y), Color(0, 0, 0, 0.35), 20)
    rr(empty_r, Color(0.52, 0.48, 0.62), 20)
    rr_outline(empty_r, Color(1, 1, 1, 0.85), 20, 4)
    txt("EMPTY", empty_r.get_center().x, empty_r.get_center().y + 4, 34, Color.WHITE, empty_r.size.x - 16.0)
    txt("no strike", empty_r.get_center().x, empty_r.get_center().y + 36, 24,
        Color(1, 1, 1, 0.90), empty_r.size.x - 16.0)
    txt("Tap a flask to pour 1 part. Over-pour? EMPTY and start the mix again.",
        398, H - 100, 26, Color(0.84, 0.80, 0.98), 716)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.36, 0.26, 0.58), Color(0.20, 0.14, 0.38))
    # stone wall bricks and shelf jars in the background
    for row in range(5):
        var by: float = top_pad + 30.0 + float(row) * 112.0
        draw_line(Vector2(0, by), Vector2(W, by), Color(1, 1, 1, 0.06), 4.0)
        for k in range(6):
            var bx: float = float(k) * 220.0 + float(row % 2) * 110.0
            draw_line(Vector2(bx, by), Vector2(bx, by + 112.0), Color(1, 1, 1, 0.06), 4.0)
    for k in range(9):
        var sx: float = 80.0 + float(k) * 140.0
        var sy: float = top_pad + 44.0 + float((k * 67) % 470)
        star(Vector2(sx, sy), 8.0, Color(1, 1, 1, 0.18))
    # crescent moon window, top right
    circ(Vector2(W - 74, top_pad + 8), 42, Color(0.99, 0.92, 0.62))
    circ(Vector2(W - 52, top_pad - 6), 36, Color(0.34, 0.25, 0.56))
    _draw_recipe()
    for i in range(3):
        _draw_flask(i)
    _draw_cauldron()
    _draw_buttons()
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(40, H - 56, W - 80, 46)
    rr(pill, Color(0.16, 0.11, 0.30, 0.96), 13)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Pour the exact target parts, then tap BREW."
    txt(line, W * 0.5, H - 25, 26, Color.WHITE, W - 120.0)

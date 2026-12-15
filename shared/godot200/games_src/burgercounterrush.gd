extends "res://scripts/game_base.gd"
## Burger Counter Rush — cooking timing. Three patties sizzle on
## the grill at once. Tap a patty to flip it while its meter is in
## the golden zone, then tap again to take it off in the done
## zone; let a meter run past the end and the patty burns (strike,
## fresh patty). With all 3 patties cooked, build the burger by
## tapping ingredients in ticket order. 4 burgers wins, 3 strikes
## loses.

const QUOTA: int = 4
const MAX_STRIKES: int = 3
const FLIP_LO: float = 0.48
const FLIP_HI: float = 0.86
const DONE_LO: float = 0.48
const DONE_HI: float = 0.90
const BURN_AT: float = 1.12
const ING_NAMES: Array = ["BUN", "PATTY", "CHEESE", "LETTUCE", "TOMATO", "TOP BUN"]

var burgers_done: int = 0
var strikes: int = 0
var phase: String = "grill"
var patties: Array = []
var sequence: Array = []
var seq_idx: int = 0
var stack: Array = []
var flip_anim: Array = [0.0, 0.0, 0.0]
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Burger Counter Rush", "tagline": "Flip golden, stack in order!", "howto": ["Tap a patty to flip it in the golden zone.", "Tap again to take it off in the done zone.", "Never let a meter run out - it burns!", "Stack in ticket order. 4 burgers wins."], "bg": Color(0.24, 0.15, 0.12), "accent": Color(0.98, 0.66, 0.24), "accent2": Color(0.92, 0.36, 0.30)}

func start_game() -> void:
    burgers_done = 0
    strikes = 0
    state = "play"
    particles = []
    _new_burger()
    msg = "Burger 1: flip patties in the golden zone!"
    msg_t = 3.6
    _update_hud()

func _new_burger() -> void:
    phase = "grill"
    seq_idx = 0
    stack = []
    patties = []
    var starts: Array = [0.0, -0.45, -0.9]
    for i in range(3):
        patties.append({"stage": 0, "cook": float(starts[i]), "speed": rng.randf_range(0.92, 1.08)})
    flip_anim = [0.0, 0.0, 0.0]
    var middle: Array = [1, 2, 3, 4]
    middle.shuffle()
    sequence = [0]
    for m in middle:
        sequence.append(int(m))
    sequence.append(5)

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("BURGERS %d/%d   STRIKES %d/%d" % [burgers_done, QUOTA, strikes, MAX_STRIKES])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-170.0, 170.0), rng.randf_range(-300.0, -70.0)), "t": 0.0, "col": col})

func _patty_center(i: int) -> Vector2:
    return Vector2(140.0 + float(i) * 220.0, 448.0)

func _patty_rect(i: int) -> Rect2:
    var c: Vector2 = _patty_center(i)
    return Rect2(c.x - 96.0, c.y - 96.0, 192.0, 210.0)

func _ing_rect(i: int) -> Rect2:
    var col: int = i % 3
    var row: int = i / 3
    return Rect2(44.0 + float(col) * 216.0, 856.0 + float(row) * 132.0, 200.0, 118.0)

func _patties_cooked() -> int:
    var n: int = 0
    for p in patties:
        var d: Dictionary = p
        if int(d["stage"]) == 2:
            n += 1
    return n

func _strike(why: String) -> void:
    strikes += 1
    _sfx("bad", 0.9)
    _update_hud()
    if strikes >= MAX_STRIKES:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "GRILL CLOSED - %d BURGERS SERVED" % burgers_done)
    else:
        msg = why + " Strike %d/%d" % [strikes, MAX_STRIKES]
        msg_t = 2.8

func tap_patty(i: int) -> bool:
    if state != "play" or phase != "grill":
        return false
    if i < 0 or i >= patties.size():
        return false
    var d: Dictionary = patties[i]
    var stage: int = int(d["stage"])
    var cook: float = float(d["cook"])
    var c: Vector2 = _patty_center(i)
    if stage == 2:
        msg = "That patty is already plated!"
        msg_t = 1.6
        _sfx("ui", 0.85)
        return false
    if cook < 0.0:
        msg = "That patty just hit the grill - wait!"
        msg_t = 1.6
        _sfx("ui", 0.85)
        return false
    if stage == 0:
        if cook < FLIP_LO:
            msg = "Too raw to flip - wait for gold!"
            msg_t = 1.8
            _sfx("ui", 0.8)
            return false
        d["stage"] = 1
        d["cook"] = 0.0
        patties[i] = d
        flip_anim[i] = 0.45
        _sfx("jump", 1.2)
        _burst(c + Vector2(0, -30.0), Color(0.99, 0.80, 0.45), 14)
        if ctx != null:
            ctx.add_score(40)
        msg = "Golden flip! Now cook side two."
        msg_t = 1.8
        return true
    if cook < DONE_LO:
        msg = "Not done yet - wait for the green!"
        msg_t = 1.8
        _sfx("ui", 0.8)
        return false
    d["stage"] = 2
    patties[i] = d
    _sfx("good", 1.15)
    _burst(c, Color(0.62, 0.92, 0.55), 16)
    if ctx != null:
        ctx.add_score(60)
    var cooked: int = _patties_cooked()
    if cooked >= 3:
        phase = "assemble"
        seq_idx = 0
        stack = []
        _sfx("coin", 1.1)
        msg = "All patties done! Stack in ticket order."
        msg_t = 3.0
    else:
        msg = "Patty plated! %d/3 cooked." % cooked
        msg_t = 1.8
    return true

func tap_ingredient(id: int) -> bool:
    if state != "play" or phase != "assemble":
        return false
    if id < 0 or id > 5 or seq_idx >= sequence.size():
        return false
    var want: int = int(sequence[seq_idx])
    var rect: Rect2 = _ing_rect(id)
    if id != want:
        _burst(rect.get_center(), Color(0.92, 0.38, 0.34), 12)
        _strike("Wrong layer - ticket wants " + str(ING_NAMES[want]) + "!")
        return false
    stack.append(id)
    seq_idx += 1
    _sfx("pop", 1.0 + float(seq_idx) * 0.12)
    _burst(Vector2(W * 0.5, 700.0), Color(0.99, 0.82, 0.45), 12)
    if ctx != null:
        ctx.add_score(50)
    if seq_idx >= sequence.size():
        burgers_done += 1
        _sfx("coin", 1.2)
        _burst(Vector2(W * 0.5, 660.0), Color(0.99, 0.85, 0.45), 28)
        if ctx != null:
            ctx.add_score(200)
        _update_hud()
        if burgers_done >= QUOTA:
            state = "over"
            _sfx("win")
            if ctx != null:
                ctx.add_score(300)
                ctx.end_game(true, "BURGER MASTER - 4 BURGERS SERVED!")
            return true
        msg = "Burger %d served! Fresh patties on." % burgers_done
        msg_t = 2.6
        _new_burger()
        return true
    msg = "Good stack. Next: " + str(ING_NAMES[int(sequence[seq_idx])])
    msg_t = 1.8
    return true

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    for i in range(3):
        if float(flip_anim[i]) > 0.0:
            flip_anim[i] = float(flip_anim[i]) - delta
    if state == "play" and phase == "grill":
        var base_speed: float = 0.155 + float(burgers_done) * 0.018
        for i in range(patties.size()):
            var d: Dictionary = patties[i]
            if int(d["stage"]) == 2:
                continue
            var cook: float = float(d["cook"]) + base_speed * float(d["speed"]) * delta
            d["cook"] = cook
            patties[i] = d
            if cook >= BURN_AT:
                _burst(_patty_center(i), Color(0.35, 0.30, 0.30), 22)
                d["stage"] = 0
                d["cook"] = -0.35
                patties[i] = d
                _strike("BURNT patty! Fresh one on the grill.")
                if state != "play":
                    break
    var kept: Array = []
    for p in particles:
        var pd: Dictionary = p
        pd["t"] = float(pd["t"]) + delta
        var vel: Vector2 = pd["vel"]
        vel.y += 520.0 * delta
        pd["vel"] = vel
        var pos: Vector2 = pd["pos"]
        pd["pos"] = pos + vel * delta
        if float(pd["t"]) < 0.9:
            kept.append(pd)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        if phase == "grill":
            for i in range(3):
                if _patty_rect(i).grow(6.0).has_point(p):
                    tap_patty(i)
                    return
            return
        for i in range(6):
            if _ing_rect(i).grow(5.0).has_point(p):
                tap_ingredient(i)
                return

func smoke_exercise() -> Dictionary:
    phase = "grill"
    var d: Dictionary = patties[0]
    d["stage"] = 0
    d["cook"] = 0.65
    patties[0] = d
    var flipped: bool = tap_patty(0)
    var d2: Dictionary = patties[0]
    var stage_after: int = int(d2["stage"])
    d2["cook"] = 0.65
    patties[0] = d2
    var plated: bool = tap_patty(0)
    var d3: Dictionary = patties[0]
    return {"ok": flipped and stage_after == 1 and plated and int(d3["stage"]) == 2, "stage": int(d3["stage"]), "strikes": strikes}

func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
    var pts: PackedVector2Array = PackedVector2Array()
    for k in range(36):
        var ang: float = float(k) * TAU / 36.0
        pts.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
    draw_colored_polygon(pts, col)

func _patty_color(stage: int, cook: float) -> Color:
    var raw: Color = Color(0.88, 0.48, 0.46)
    var golden: Color = Color(0.62, 0.38, 0.22)
    var dark: Color = Color(0.30, 0.20, 0.14)
    var t: float = clampf(cook, 0.0, 1.12)
    if stage == 1:
        raw = Color(0.70, 0.44, 0.30)
    if t < 0.65:
        return raw.lerp(golden, t / 0.65)
    return golden.lerp(dark, clampf((t - 0.65) / 0.47, 0.0, 1.0))

func _draw_patty(i: int) -> void:
    var d: Dictionary = patties[i]
    var stage: int = int(d["stage"])
    var cook: float = float(d["cook"])
    var c: Vector2 = _patty_center(i)
    var lift: float = 0.0
    var squash: float = 1.0
    if float(flip_anim[i]) > 0.0:
        var ft: float = float(flip_anim[i]) / 0.45
        lift = sin(ft * PI) * 74.0
        squash = 0.35 + absf(cos(ft * PI)) * 0.65
    if stage == 2:
        _ellipse(c + Vector2(0, 34.0), 88.0, 26.0, Color(0.95, 0.94, 0.92))
        _ellipse(c + Vector2(0, 30.0), 72.0, 20.0, Color(0.86, 0.86, 0.84))
        _ellipse(c + Vector2(0, 8.0), 74.0, 30.0, Color(0.58, 0.36, 0.21))
        _ellipse(c + Vector2(0, -2.0), 66.0, 24.0, Color(0.66, 0.42, 0.25))
        txt("DONE!", c.x, c.y - 58.0, 32, Color(0.55, 0.98, 0.60), 160.0)
        return
    var pc: Vector2 = c + Vector2(0, -lift)
    _ellipse(c + Vector2(0, 40.0), 80.0, 20.0, Color(0, 0, 0, 0.35))
    var col: Color = _patty_color(stage, cook)
    _ellipse(pc + Vector2(0, 14.0), 82.0, 34.0 * squash, Color(col.r * 0.72, col.g * 0.72, col.b * 0.72))
    _ellipse(pc, 82.0, 38.0 * squash, col)
    _ellipse(pc + Vector2(-18.0, -10.0 * squash), 44.0, 18.0 * squash, Color(col.r * 1.14, col.g * 1.14, col.b * 1.14))
    for k in range(4):
        var gx: float = pc.x - 48.0 + float(k) * 32.0
        draw_line(Vector2(gx, pc.y - 22.0 * squash), Vector2(gx + 10.0, pc.y + 22.0 * squash), Color(0, 0, 0, 0.28), 8.0)
    if cook > 0.25:
        for k in range(3):
            var sx: float = pc.x - 40.0 + float(k) * 40.0 + sin(time * 6.0 + float(i * 3 + k)) * 6.0
            var sy: float = pc.y - 62.0 - fmod(time * 46.0 + float(k) * 26.0, 52.0)
            circ(Vector2(sx, sy), 9.0, Color(1, 1, 1, 0.30))
    var label: String = "SIDE 1 - FLIP IN GOLD" if stage == 0 else "SIDE 2 - TAKE OFF IN GREEN"
    if cook < 0.0:
        label = "JUST LANDED..."
    txt(label, c.x, c.y - 92.0, 22, Color(0.99, 0.90, 0.76), 212.0)
    var bar: Rect2 = Rect2(c.x - 88.0, c.y + 66.0, 176.0, 26.0)
    rr(bar, Color(0.72, 0.30, 0.28), 10)
    var lo: float = FLIP_LO if stage == 0 else DONE_LO
    var hi: float = FLIP_HI if stage == 0 else DONE_HI
    var zx: float = bar.position.x + bar.size.x * lo / BURN_AT
    var zw: float = bar.size.x * (hi - lo) / BURN_AT
    var zcol: Color = Color(0.98, 0.78, 0.30) if stage == 0 else Color(0.38, 0.85, 0.42)
    rr(Rect2(zx, bar.position.y, zw, bar.size.y), zcol, 8)
    rr_outline(bar, Color(0.14, 0.10, 0.08), 10, 3)
    var frac: float = clampf(cook / BURN_AT, 0.0, 1.0)
    var mx: float = bar.position.x + bar.size.x * frac
    draw_line(Vector2(mx, bar.position.y - 10.0), Vector2(mx, bar.position.y + bar.size.y + 10.0), Color.WHITE, 7.0)
    if cook >= lo and cook <= hi:
        var pulse: float = 0.65 + sin(time * 8.0) * 0.35
        rr_outline(bar.grow(7.0), Color(zcol.r, zcol.g, zcol.b, pulse), 13, 6)
        txt("TAP!", c.x, bar.position.y + 62.0, 30, zcol, 120.0)
    elif cook > hi:
        txt("HURRY!", c.x, bar.position.y + 62.0, 28, Color(1.0, 0.45, 0.40), 140.0)

func _draw_layer(id: int, c: Vector2, w: float) -> void:
    if id == 0:
        _ellipse(c, w * 0.5, 24.0, Color(0.92, 0.66, 0.34))
        _ellipse(c + Vector2(0, -6.0), w * 0.46, 18.0, Color(0.98, 0.76, 0.44))
    elif id == 1:
        _ellipse(c, w * 0.5, 26.0, Color(0.55, 0.34, 0.20))
        _ellipse(c + Vector2(0, -7.0), w * 0.45, 19.0, Color(0.64, 0.40, 0.24))
    elif id == 2:
        var pts: PackedVector2Array = PackedVector2Array([c + Vector2(-w * 0.52, -8.0), c + Vector2(w * 0.52, -8.0), c + Vector2(w * 0.40, 16.0), c + Vector2(w * 0.16, 4.0), c + Vector2(-w * 0.10, 18.0), c + Vector2(-w * 0.34, 4.0), c + Vector2(-w * 0.46, 14.0)])
        draw_colored_polygon(pts, Color(0.99, 0.78, 0.28))
    elif id == 3:
        for k in range(7):
            var lx: float = c.x - w * 0.44 + float(k) * w * 0.147
            circ(Vector2(lx, c.y + sin(float(k) * 1.9) * 6.0), 24.0, Color(0.52, 0.85, 0.42))
        rr(Rect2(c.x - w * 0.5, c.y - 12.0, w, 20.0), Color(0.62, 0.92, 0.50), 9)
    elif id == 4:
        _ellipse(c, w * 0.48, 22.0, Color(0.92, 0.32, 0.28))
        _ellipse(c + Vector2(0, -5.0), w * 0.42, 16.0, Color(0.98, 0.44, 0.38))
        for k in range(5):
            circ(c + Vector2(-w * 0.3 + float(k) * w * 0.15, -6.0), 5.0, Color(0.99, 0.80, 0.70))
    else:
        _ellipse(c + Vector2(0, 8.0), w * 0.5, 24.0, Color(0.92, 0.66, 0.34))
        circ(c + Vector2(0, -16.0), w * 0.34, Color(0.98, 0.74, 0.40))
        _ellipse(c + Vector2(0, -4.0), w * 0.48, 30.0, Color(0.98, 0.74, 0.40))
        for k in range(8):
            var sx: float = c.x - w * 0.32 + float(k % 4) * w * 0.21
            var sy: float = c.y - 34.0 + float(k / 4) * 20.0
            circ(Vector2(sx, sy), 5.0, Color(0.99, 0.92, 0.74))

func _draw_ticket() -> void:
    txt("TICKET - STACK IN THIS ORDER", W * 0.5, 606.0, 28, Color(0.99, 0.90, 0.76), W - 60.0)
    for k in range(sequence.size()):
        var id: int = int(sequence[k])
        var chip: Rect2 = Rect2(36.0 + float(k) * 110.0, 618.0, 102.0, 48.0)
        var done: bool = k < seq_idx
        var current: bool = k == seq_idx and phase == "assemble"
        if current:
            var pulse: float = 0.75 + sin(time * 7.0) * 0.25
            rr(chip.grow(6.0), Color(0.99, 0.82, 0.40, pulse), 15)
        rr(chip, Color(0.38, 0.85, 0.42) if done else Color(0.97, 0.94, 0.86), 13)
        txt(str(k + 1) + ". " + str(ING_NAMES[id]), chip.get_center().x, chip.get_center().y + 9.0, 21, Color(0.25, 0.20, 0.16), 98.0)

func _draw_stack() -> void:
    var base_y: float = 812.0
    _ellipse(Vector2(W * 0.5, base_y + 18.0), 190.0, 30.0, Color(0.95, 0.94, 0.92))
    _ellipse(Vector2(W * 0.5, base_y + 14.0), 164.0, 24.0, Color(0.85, 0.85, 0.83))
    if stack.is_empty():
        txt("EMPTY PLATE", W * 0.5, base_y - 6.0, 26, Color(0.55, 0.50, 0.46), 240.0)
    for k in range(stack.size()):
        var id: int = int(stack[k])
        var ly: float = base_y - 12.0 - float(k) * 26.0
        _draw_layer(id, Vector2(W * 0.5, ly), 300.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.38, 0.24, 0.18), Color(0.20, 0.13, 0.11))
    for k in range(5):
        var lx: float = 60.0 + float(k) * 150.0
        draw_line(Vector2(lx, top_pad), Vector2(lx, 330.0), Color(0, 0, 0, 0.15), 5.0)
    var phase_line: String = "PHASE 1 - WORK THE GRILL" if phase == "grill" else "PHASE 2 - BUILD THE BURGER"
    txt(phase_line, W * 0.5, top_pad + 52.0, 34, Color(0.99, 0.90, 0.76), W - 60.0)
    for k in range(QUOTA):
        var px: float = W * 0.5 + (float(k) - 1.5) * 76.0
        var done: bool = k < burgers_done
        var bc: Vector2 = Vector2(px, top_pad + 104.0)
        _ellipse(bc + Vector2(0, 10.0), 30.0, 11.0, Color(0.92, 0.66, 0.34) if done else Color(1, 1, 1, 0.20))
        _ellipse(bc, 30.0, 10.0, Color(0.55, 0.34, 0.20) if done else Color(1, 1, 1, 0.16))
        _ellipse(bc + Vector2(0, -11.0), 28.0, 13.0, Color(0.98, 0.74, 0.40) if done else Color(1, 1, 1, 0.20))
    var grill: Rect2 = Rect2(28.0, 300.0, W - 56.0, 280.0)
    rr(Rect2(grill.position.x, grill.position.y + 9.0, grill.size.x, grill.size.y), Color(0, 0, 0, 0.40), 24)
    rr(grill, Color(0.22, 0.20, 0.22), 24)
    for k in range(9):
        var fy: float = grill.position.y + 34.0 + float(k) * 30.0
        var flick: float = sin(time * 11.0 + float(k) * 1.7) * 5.0
        draw_line(Vector2(grill.position.x + 20.0, fy), Vector2(grill.position.x + grill.size.x - 20.0, fy), Color(0.45, 0.45, 0.50), 7.0)
        for j in range(6):
            var fx: float = grill.position.x + 70.0 + float(j) * 104.0 + flick
            var flame: PackedVector2Array = PackedVector2Array([Vector2(fx - 13.0, fy + 8.0), Vector2(fx, fy - 20.0 - absf(flick)), Vector2(fx + 13.0, fy + 8.0)])
            draw_colored_polygon(flame, Color(0.98, 0.55, 0.20, 0.55))
    rr_outline(grill, Color(0.55, 0.52, 0.55), 24, 5)
    txt("HOT GRILL", W * 0.5, 330.0, 26, Color(0.99, 0.80, 0.55), 260.0)
    for i in range(3):
        _draw_patty(i)
    _draw_ticket()
    _draw_stack()
    for i in range(6):
        var rect: Rect2 = _ing_rect(i)
        var active: bool = phase == "assemble"
        var used: bool = stack.has(i)
        rr(Rect2(rect.position.x, rect.position.y + 7.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.35), 18)
        var bg: Color = Color(0.97, 0.94, 0.86) if active else Color(0.70, 0.66, 0.62)
        if used:
            bg = Color(0.62, 0.88, 0.62)
        rr(rect, bg, 18)
        rr_outline(rect, Color(0.35, 0.26, 0.20), 18, 4)
        _draw_layer(i, rect.get_center() + Vector2(0, -20.0), 132.0)
        txt(str(ING_NAMES[i]), rect.get_center().x, rect.position.y + rect.size.y - 16.0, 26, Color(0.25, 0.20, 0.16), 188.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.14, 0.09, 0.08, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Flip in gold, plate in green, stack the ticket."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 100.0)

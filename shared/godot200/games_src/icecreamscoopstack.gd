extends "res://scripts/game_base.gd"
## Ice Cream Scoop Stack - portrait order matching. Each ticket lists
## a cone of 3 to 5 scoops in order, bottom scoop first. Tap the
## flavor tubs in exactly that order to stack the cone. A wrong flavor
## is a strike and the cone resets. Serve 8 cones to win; 3 strikes
## loses.

const GOAL: int = 8
const MAX_STRIKES: int = 3
const FLAVORS: Array = ["VANILLA", "CHOCOLATE", "STRAWBERRY", "MINT", "MANGO", "BLUEBERRY"]
const SHORT: Array = ["VANILLA", "CHOCO", "STRAWBERRY", "MINT", "MANGO", "BLUEBERRY"]
const COLS: Array = [Color(0.99, 0.94, 0.80), Color(0.48, 0.30, 0.20), Color(0.98, 0.62, 0.72), Color(0.62, 0.90, 0.70), Color(0.99, 0.72, 0.34), Color(0.55, 0.58, 0.94)]
const DARK_COLS: Array = [Color(0.90, 0.82, 0.62), Color(0.36, 0.22, 0.14), Color(0.90, 0.48, 0.60), Color(0.44, 0.76, 0.54), Color(0.92, 0.58, 0.24), Color(0.42, 0.45, 0.82)]

var ticket: Array = []
var stack: Array = []
var served: int = 0
var strikes: int = 0
var pop_t: float = 0.0
var shake_t: float = 0.0
var serve_t: float = 0.0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Ice Cream Scoop Stack",
        "tagline": "Stack every scoop in ticket order!",
        "howto": ["Read the ticket: scoops listed bottom first.",
            "Tap flavor tubs in exactly that order.",
            "A wrong flavor melts the cone - strike!",
            "Serve 8 cones to win. 3 strikes loses."],
        "bg": Color(0.55, 0.78, 0.86), "accent": Color(0.98, 0.62, 0.72),
        "accent2": Color(0.99, 0.82, 0.40)}

func start_game() -> void:
    served = 0
    strikes = 0
    pop_t = 0.0
    shake_t = 0.0
    serve_t = 0.0
    state = "play"
    particles = []
    _new_ticket()
    msg = "New ticket! Tap the BOTTOM flavor first."
    msg_t = 3.8
    _update_hud()

func _new_ticket() -> void:
    stack = []
    var count: int = mini(5, 3 + int(served / 3))
    ticket = []
    for i in range(count):
        var f: int = rng.randi_range(0, 5)
        var guard: int = 0
        while ticket.size() > 0 and f == int(ticket[ticket.size() - 1]) and guard < 10:
            f = rng.randi_range(0, 5)
            guard += 1
        ticket.append(f)

func _tub_rect(i: int) -> Rect2:
    var tw: float = (W - 72.0 - 32.0) / 3.0
    var x: float = 36.0 + float(i % 3) * (tw + 16.0)
    var y: float = H - 416.0 + float(i / 3) * 132.0
    return Rect2(x, y, tw, 116.0)

func _cone_base() -> Vector2:
    return Vector2(W * 0.5, top_pad + 530.0)

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("CONES %d/%d   STRIKES %d/%d" % [served, GOAL, strikes, MAX_STRIKES])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-180, 180), rng.randf_range(-320, -80)), "t": 0.0, "col": col})

func tap_flavor(i: int) -> bool:
    if state != "play" or i < 0 or i > 5:
        return false
    if stack.size() >= ticket.size():
        return false
    var want: int = int(ticket[stack.size()])
    if i != want:
        strikes += 1
        shake_t = 0.7
        stack = []
        var want_name: String = str(FLAVORS[want])
        var got_name: String = str(FLAVORS[i])
        _sfx("bad", 0.9)
        _burst(_cone_base() + Vector2(0, -120), Color(0.94, 0.52, 0.30), 16)
        msg = "Wrong scoop! Needed %s, not %s. Strike %d/%d" % [want_name, got_name, strikes, MAX_STRIKES]
        msg_t = 3.4
        _update_hud()
        if strikes >= MAX_STRIKES:
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "PARLOR CLOSED - %d CONES SERVED" % served)
        return false
    stack.append(i)
    pop_t = 0.35
    if ctx != null:
        ctx.add_score(40)
    _sfx("pop", 1.0 + float(stack.size()) * 0.09)
    var scoop_y: float = _cone_base().y - 62.0 - float(stack.size() - 1) * 52.0
    var col: Color = COLS[i]
    _burst(Vector2(W * 0.5, scoop_y - 30.0), col, 10)
    if stack.size() >= ticket.size():
        served += 1
        serve_t = 1.2
        var gained: int = 150 + ticket.size() * 30
        if ctx != null:
            ctx.add_score(gained)
        _sfx("coin", 1.1)
        _burst(Vector2(W * 0.5, scoop_y - 80.0), Color(0.99, 0.88, 0.55), 22)
        msg = "Cone served! +%d  (%d/%d)" % [gained, served, GOAL]
        msg_t = 2.8
        _update_hud()
        if served >= GOAL:
            state = "over"
            _sfx("win")
            if ctx != null:
                ctx.add_score(400)
                ctx.end_game(true, "SCOOP MASTER - %d CONES SERVED!" % served)
            return true
        _new_ticket()
        return true
    var next_name: String = str(FLAVORS[int(ticket[stack.size()])])
    msg = "Nice scoop! Next on the ticket: %s." % next_name
    msg_t = 2.2
    return true

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if pop_t > 0.0:
        pop_t -= delta
    if shake_t > 0.0:
        shake_t -= delta
    if serve_t > 0.0:
        serve_t -= delta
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
        for i in range(6):
            if _tub_rect(i).grow(4.0).has_point(p):
                tap_flavor(i)
                return

func smoke_exercise() -> Dictionary:
    ticket = [0, 2, 1]
    stack = []
    var ok_tap: bool = tap_flavor(0)
    return {"ok": ok_tap and stack.size() == 1, "stack": stack.size(), "served": served}

func _draw_scoop(c: Vector2, flavor: int, r: float) -> void:
    var col: Color = COLS[flavor]
    var dark: Color = DARK_COLS[flavor]
    circ(c, r, col)
    circ(c + Vector2(-r * 0.62, r * 0.55), r * 0.38, col)
    circ(c + Vector2(0, r * 0.72), r * 0.42, col)
    circ(c + Vector2(r * 0.62, r * 0.55), r * 0.38, col)
    circ(c + Vector2(-r * 0.35, -r * 0.38), r * 0.30, Color(1, 1, 1, 0.55))
    for k in range(5):
        var ang: float = float(k) * 1.35 + float(flavor)
        var dp: Vector2 = c + Vector2(cos(ang) * r * 0.55, sin(ang) * r * 0.45)
        circ(dp, r * 0.11, dark)
    if flavor == 2:
        circ(c + Vector2(r * 0.3, -r * 0.55), r * 0.18, Color(0.92, 0.36, 0.42))
    if flavor == 3:
        circ(c + Vector2(-r * 0.45, -r * 0.6), r * 0.16, Color(0.36, 0.42, 0.30))
        circ(c + Vector2(r * 0.5, r * 0.1), r * 0.14, Color(0.36, 0.42, 0.30))

func _draw_cone() -> void:
    var base: Vector2 = _cone_base()
    var shake: float = sin(time * 44.0) * 6.0 if shake_t > 0.0 else 0.0
    var cx: float = base.x + shake
    circ(Vector2(cx, base.y + 196), 86, Color(0, 0, 0, 0.16))
    rr(Rect2(cx - 96, base.y + 182, 192, 22), Color(0.72, 0.56, 0.44), 10)
    var cone: PackedVector2Array = PackedVector2Array([Vector2(cx - 78, base.y), Vector2(cx + 78, base.y), Vector2(cx, base.y + 188)])
    draw_colored_polygon(cone, Color(0.88, 0.62, 0.34))
    for k in range(5):
        var t: float = float(k) / 4.0
        var top_x: float = lerpf(cx - 66.0, cx + 66.0, t)
        draw_line(Vector2(top_x, base.y + 8), Vector2(cx + (top_x - cx) * 0.18, base.y + 168), Color(0.72, 0.47, 0.24), 6.0)
    for k in range(4):
        var yy: float = base.y + 34.0 + float(k) * 40.0
        var half: float = 78.0 * (1.0 - (yy - base.y) / 200.0)
        draw_line(Vector2(cx - half, yy), Vector2(cx + half, yy), Color(0.72, 0.47, 0.24), 6.0)
    rr(Rect2(cx - 86, base.y - 16, 172, 30), Color(0.94, 0.70, 0.40), 12)
    rr_outline(Rect2(cx - 86, base.y - 16, 172, 30), Color(0.72, 0.47, 0.24), 12, 4)
    for i in range(stack.size()):
        var sy: float = base.y - 62.0 - float(i) * 52.0
        var r: float = 62.0
        if i == stack.size() - 1 and pop_t > 0.0:
            r = 62.0 + pop_t * 36.0
        _draw_scoop(Vector2(cx, sy), int(stack[i]), r)
    if state == "play" and stack.size() < ticket.size():
        var gy: float = base.y - 62.0 - float(stack.size()) * 52.0
        var pulse: float = 0.45 + sin(time * 4.5) * 0.2
        ring(Vector2(cx, gy), 56.0, Color(1, 1, 1, pulse), 5.0)
        txt("NEXT", cx, gy + 10, 28, Color(1, 1, 1, pulse + 0.25), 130)
    if serve_t > 0.0:
        var top_y: float = base.y - 62.0 - float(maxi(0, stack.size() - 1)) * 52.0
        circ(Vector2(cx, top_y - 66), 17, Color(0.92, 0.32, 0.38))
        circ(Vector2(cx - 6, top_y - 72), 5, Color(1, 1, 1, 0.9))
        draw_line(Vector2(cx, top_y - 80), Vector2(cx + 14, top_y - 102), Color(0.40, 0.62, 0.34), 5.0)
        txt("SERVED!", cx, top_y - 122, 36, Color(0.99, 0.88, 0.50), 240)

func _draw_ticket() -> void:
    var card: Rect2 = Rect2(36, top_pad + 14, W - 72, 236)
    rr(Rect2(card.position.x, card.position.y + 7, card.size.x, card.size.y), Color(0, 0, 0, 0.24), 20)
    rr(card, Color(0.99, 0.97, 0.92), 20)
    rr_outline(card, Color(0.98, 0.62, 0.72), 20, 5)
    for k in range(12):
        var hx: float = card.position.x + 30.0 + float(k) * 54.0
        circ(Vector2(hx, card.position.y + 16), 7, Color(0.88, 0.80, 0.72))
    txt("TICKET #%d - BOTTOM SCOOP FIRST" % (served + 1), card.get_center().x, card.position.y + 56, 31, Color(0.50, 0.36, 0.40), W - 110.0)
    var n: int = ticket.size()
    for i in range(n):
        var flavor: int = int(ticket[i])
        var col: Color = COLS[flavor]
        var chip_w: float = (card.size.x - 56.0 - float(n - 1) * 12.0) / float(n)
        var chip: Rect2 = Rect2(card.position.x + 28.0 + float(i) * (chip_w + 12.0), card.position.y + 78, chip_w, 104)
        var is_next: bool = i == stack.size() and state == "play"
        var is_done: bool = i < stack.size()
        var fill: Color = Color(0.94, 0.90, 0.84)
        if is_next:
            var pulse: float = 0.5 + sin(time * 6.0) * 0.5
            fill = Color(0.99, 0.92, 0.72).lerp(Color(0.99, 0.84, 0.52), pulse)
        rr(chip, fill, 14)
        var border: Color = Color(0.99, 0.70, 0.30) if is_next else Color(0.82, 0.74, 0.66)
        rr_outline(chip, border, 14, 6 if is_next else 3)
        circ(Vector2(chip.get_center().x, chip.position.y + 36), 24, col)
        circ(Vector2(chip.get_center().x - 14, chip.position.y + 48), 10, col)
        circ(Vector2(chip.get_center().x + 14, chip.position.y + 48), 10, col)
        circ(Vector2(chip.get_center().x - 8, chip.position.y + 28), 7, Color(1, 1, 1, 0.6))
        var short_name: String = str(SHORT[flavor])
        txt(short_name, chip.get_center().x, chip.position.y + 86, 20, Color(0.42, 0.32, 0.32), chip_w + 22.0)
        var badge: Vector2 = Vector2(chip.position.x + 20, chip.position.y + 20)
        circ(badge, 16, Color(0.42, 0.72, 0.48) if is_done else Color(0.72, 0.62, 0.58))
        if is_done:
            draw_line(badge + Vector2(-7, 0), badge + Vector2(-2, 6), Color.WHITE, 5.0)
            draw_line(badge + Vector2(-2, 6), badge + Vector2(8, -6), Color.WHITE, 5.0)
        else:
            txt(str(i + 1), badge.x, badge.y + 9, 24, Color.WHITE, 30)
        if i == 0:
            txt("BOTTOM", chip.get_center().x, chip.position.y + chip.size.y + 30, 22, Color(0.62, 0.48, 0.48), chip_w + 30.0)
        if i == n - 1:
            txt("TOP", chip.get_center().x, chip.position.y + chip.size.y + 30, 22, Color(0.62, 0.48, 0.48), chip_w + 30.0)
        if i < n - 1:
            txt(">", chip.position.x + chip.size.x + 6, chip.get_center().y + 10, 30, Color(0.72, 0.60, 0.56), 24)

func _draw_tub(i: int) -> void:
    var rect: Rect2 = _tub_rect(i)
    var col: Color = COLS[i]
    var dark: Color = DARK_COLS[i]
    rr(Rect2(rect.position.x, rect.position.y + 6, rect.size.x, rect.size.y), Color(0, 0, 0, 0.24), 18)
    rr(rect, Color(0.94, 0.96, 0.98), 18)
    rr_outline(rect, dark, 18, 4)
    var surf: Rect2 = Rect2(rect.position.x + 12, rect.position.y + 12, rect.size.x - 24, 52)
    rr(surf, col, 14)
    circ(Vector2(rect.position.x + 44, rect.position.y + 34), 20, col)
    circ(Vector2(rect.get_center().x, rect.position.y + 26), 24, col)
    circ(Vector2(rect.position.x + rect.size.x - 44, rect.position.y + 34), 20, col)
    circ(Vector2(rect.get_center().x - 16, rect.position.y + 18), 9, Color(1, 1, 1, 0.65))
    for k in range(4):
        var dx: float = rect.position.x + 34.0 + float(k) * (rect.size.x - 68.0) / 3.0
        circ(Vector2(dx, rect.position.y + 44), 6, dark)
    var spoon_x: float = rect.position.x + rect.size.x - 34.0
    draw_line(Vector2(spoon_x, rect.position.y + 40), Vector2(spoon_x + 16, rect.position.y - 8), Color(0.78, 0.80, 0.84), 8.0)
    circ(Vector2(spoon_x + 18, rect.position.y - 12), 11, Color(0.86, 0.88, 0.92))
    var label: String = str(SHORT[i])
    txt(label, rect.get_center().x, rect.position.y + rect.size.y - 16, 27, Color(0.38, 0.32, 0.34), rect.size.x + 14.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.72, 0.88, 0.94), Color(0.50, 0.74, 0.84))
    for k in range(6):
        var sx: float = float(k) * 144.0
        var stripe: PackedVector2Array = PackedVector2Array([Vector2(sx, top_pad), Vector2(sx + 72, top_pad), Vector2(sx + 20, H), Vector2(sx - 52, H)])
        draw_colored_polygon(stripe, Color(1, 1, 1, 0.13))
    for k in range(8):
        var bx: float = 50.0 + fmod(float(k) * 197.0, W - 100.0)
        var by: float = top_pad + 290.0 + fmod(float(k) * 151.0 + time * 14.0, 420.0)
        ring(Vector2(bx, by), 13.0 + float(k % 3) * 5.0, Color(1, 1, 1, 0.35), 3.5)
    _draw_ticket()
    txt("TAP THE TUBS IN TICKET ORDER", W * 0.5, H - 436, 29, Color(0.24, 0.44, 0.52), W - 80.0)
    _draw_cone()
    for i in range(6):
        _draw_tub(i)
    for k in range(GOAL):
        var px: float = 64.0 + float(k) * 46.0
        var got: bool = k < served
        var cone_col: Color = Color(0.88, 0.62, 0.34) if got else Color(1, 1, 1, 0.30)
        var mini: PackedVector2Array = PackedVector2Array([Vector2(px - 13, H - 150), Vector2(px + 13, H - 150), Vector2(px, H - 116)])
        draw_colored_polygon(mini, cone_col)
        var scoop_cols: Array = [Color(0.98, 0.62, 0.72), Color(0.62, 0.90, 0.70), Color(0.99, 0.94, 0.80), Color(0.55, 0.58, 0.94)]
        var sc: Color = scoop_cols[k % 4]
        circ(Vector2(px, H - 158), 14, sc if got else Color(1, 1, 1, 0.30))
    for k in range(MAX_STRIKES):
        var sx2: float = W - 150.0 + float(k) * 44.0
        var used: bool = k < strikes
        var xcol: Color = Color(0.94, 0.40, 0.34) if used else Color(1, 1, 1, 0.35)
        draw_line(Vector2(sx2 - 11, H - 161), Vector2(sx2 + 11, H - 139), xcol, 7.0)
        draw_line(Vector2(sx2 + 11, H - 161), Vector2(sx2 - 11, H - 139), xcol, 7.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36, H - 108, W - 72, 58)
    rr(pill, Color(0.22, 0.40, 0.48, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Follow the ticket from bottom scoop to top."
    txt(line, W * 0.5, H - 70, 26, Color.WHITE, W - 100.0)

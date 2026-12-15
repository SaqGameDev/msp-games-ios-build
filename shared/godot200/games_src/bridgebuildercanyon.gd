extends "res://scripts/game_base.gd"
## Bridge Builder Canyon — landscape 1280x720. A delivery cart must cross
## three desert canyons. Tap a deck slot to cycle empty -> plank ->
## cable+plank inside a tight parts budget. Slots marked with two load
## pips sag and snap under a plain plank, so spend cables where the span
## is weakest (rock piers help). TEST sends the cart over; a fall costs
## one of three lives. Clear all three crossings to win.

const CROSSINGS: int = 3
const START_LIVES: int = 3
const DECK_Y: float = 408.0
const CART_SPEED: float = 255.0
# Per crossing: slot count, required strength per slot (1 plank, 2 cable),
# parts budget (minimum build cost + 1 spare), canyon half-width.
const CROSS_DATA: Array = [
    {"name": "COYOTE GULCH", "slots": 5, "req": [1, 1, 2, 1, 1],
        "budget": 7, "half": 330.0},
    {"name": "RED ROCK SPAN", "slots": 6, "req": [1, 2, 2, 1, 2, 1],
        "budget": 10, "half": 380.0},
    {"name": "EAGLE CHASM", "slots": 7, "req": [1, 2, 1, 2, 1, 2, 1],
        "budget": 11, "half": 425.0},
]

var cross_i: int = 0
var lives: int = START_LIVES
var slots: Array = []         # int per slot: 0 empty, 1 plank, 2 cable+plank
var reqs: Array = []          # int required strength per slot
var budget: int = 7
var half_span: float = 330.0
var state: String = "build"   # build | testing | falling | crossed | over
var state_t: float = 0.0
var cart_x: float = 120.0
var cart_y: float = DECK_Y
var cart_vy: float = 0.0
var cart_rot: float = 0.0
var wheel_rot: float = 0.0
var break_slot: int = -1
var break_t: float = 0.0
var sag: Array = []           # float visual sag per slot while testing
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var press_flash: int = -1
var flash_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Bridge Builder Canyon",
        "tagline": "Planks, cables and one brave cart!",
        "howto": ["Tap a slot: empty, then plank, then cable+plank.",
            "Two load pips means that slot needs a cable to hold.",
            "Mind the parts budget, then press TEST to send the cart.",
            "Cross all 3 canyons. Three falls and the cart is done!"],
        "bg": Color(0.98, 0.72, 0.45), "accent": Color(0.85, 0.42, 0.24),
        "accent2": Color(0.30, 0.62, 0.72)}

func start_game() -> void:
    cross_i = 0
    lives = START_LIVES
    particles = []
    _load_crossing(0)
    msg = "Coyote Gulch: tap slots to build, then press TEST!"
    msg_t = 3.2
    _update_hud()

func _load_crossing(i: int) -> void:
    cross_i = i
    var data: Dictionary = CROSS_DATA[i]
    var n: int = int(data["slots"])
    reqs = []
    var rlist: Array = data["req"]
    for r in rlist:
        reqs.append(int(r))
    budget = int(data["budget"])
    half_span = float(data["half"])
    slots = []
    sag = []
    for s in range(n):
        slots.append(0)
        sag.append(0.0)
    state = "build"
    break_slot = -1
    _reset_cart()
    _update_hud()

func _reset_cart() -> void:
    cart_x = W * 0.5 - half_span - 92.0
    cart_y = DECK_Y
    cart_vy = 0.0
    cart_rot = 0.0

func _span_left() -> float:
    return W * 0.5 - half_span

func _slot_w() -> float:
    return half_span * 2.0 / float(maxi(slots.size(), 1))

func _slot_rect(i: int) -> Rect2:
    return Rect2(_span_left() + float(i) * _slot_w(), DECK_Y - 54.0,
        _slot_w(), 108.0)

func parts_used() -> int:
    var total: int = 0
    for s in slots:
        total += int(s)
    return total

func slot_holds(i: int) -> bool:
    return int(slots[i]) >= int(reqs[i])

func bridge_ok() -> bool:
    if parts_used() > budget:
        return false
    for i in range(slots.size()):
        if not slot_holds(i):
            return false
    return true

func cycle_slot(i: int) -> void:
    if state != "build" or i < 0 or i >= slots.size():
        return
    var cur: int = int(slots[i])
    var nxt: int = (cur + 1) % 3
    var cost_delta: int = nxt - cur
    if parts_used() + cost_delta > budget:
        _sfx("bad", 0.85)
        msg = "Parts budget full! Tap a built slot to reclaim parts."
        msg_t = 2.0
        return
    slots[i] = nxt
    press_flash = i
    flash_t = 0.18
    if nxt == 0:
        _sfx("ui", 0.75)
        msg = "Slot cleared. Parts %d/%d." % [parts_used(), budget]
    elif nxt == 1:
        _sfx("hit", 0.9)
        msg = "Plank laid. Parts %d/%d." % [parts_used(), budget]
    else:
        _sfx("power", 0.95)
        msg = "Cable rigged - that slot is strong now. Parts %d/%d." % [
            parts_used(), budget]
    msg_t = 1.8
    _update_hud()

func _test_rect() -> Rect2:
    return Rect2(W * 0.5 - 30.0, H - 142.0, 300.0, 84.0)

func _clear_rect() -> Rect2:
    return Rect2(W * 0.5 - 330.0, H - 142.0, 240.0, 84.0)

func start_test() -> void:
    if state != "build":
        return
    state = "testing"
    break_slot = -1
    break_t = 0.0
    _reset_cart()
    for i in range(sag.size()):
        sag[i] = 0.0
    _sfx("jump", 0.85)
    msg = "Here goes the cart... hold, bridge, hold!"
    msg_t = 2.2
    _update_hud()

func _clear_bridge() -> void:
    if state != "build":
        return
    for i in range(slots.size()):
        slots[i] = 0
    _sfx("ui", 0.8)
    msg = "Bridge cleared. All parts back in the wagon."
    msg_t = 1.8
    _update_hud()

func tap_at(p: Vector2) -> bool:
    if state != "build":
        return false
    if _test_rect().has_point(p):
        press_flash = 90
        flash_t = 0.18
        start_test()
        return true
    if _clear_rect().has_point(p):
        press_flash = 91
        flash_t = 0.18
        _clear_bridge()
        return true
    for i in range(slots.size()):
        if _slot_rect(i).has_point(p):
            cycle_slot(i)
            return true
    return false

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        tap_at(press_pos(event))

func _update_hud() -> void:
    if ctx == null:
        return
    ctx.set_hud("CROSSING %d/%d   PARTS %d/%d   LIVES %d" % [cross_i + 1,
        CROSSINGS, parts_used(), budget, lives])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int, up: float = -300.0) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220, 220),
            rng.randf_range(up, up * 0.25)), "t": 0.0, "col": col})

func _cart_slot() -> int:
    var rel: float = cart_x - _span_left()
    if rel < 0.0 or rel >= half_span * 2.0:
        return -1
    return clampi(int(floor(rel / _slot_w())), 0, slots.size() - 1)

func _start_fall(slot_i: int, reason: String) -> void:
    state = "falling"
    break_slot = slot_i
    cart_vy = 30.0
    _sfx("hurt", 0.8)
    if slot_i >= 0 and int(slots[slot_i]) > 0:
        _burst(Vector2(cart_x, DECK_Y + 16.0), Color(0.72, 0.50, 0.30), 22)
        slots[slot_i] = 0
    msg = reason
    msg_t = 2.8
    _update_hud()

func _step_cart(delta: float) -> void:
    if state == "testing":
        cart_x += CART_SPEED * delta
        wheel_rot += CART_SPEED * delta / 17.0
        var si: int = _cart_slot()
        # Sag follows the cart: cables barely dip, weak planks groan.
        for i in range(sag.size()):
            var target: float = 0.0
            if i == si:
                if int(slots[i]) == 2:
                    target = 5.0
                elif int(slots[i]) == 1:
                    target = 10.0 + float(int(reqs[i]) - 1) * 16.0
            sag[i] = lerpf(float(sag[i]), target, minf(delta * 7.0, 1.0))
        if si >= 0:
            var center: float = _span_left() + (float(si) + 0.5) * _slot_w()
            if int(slots[si]) == 0 and cart_x >= center - _slot_w() * 0.30:
                _start_fall(si, "Gap in the deck! The cart tumbles...")
                return
            if int(slots[si]) == 1 and int(reqs[si]) == 2 \
                    and cart_x >= center:
                break_t += delta
                if break_t > 0.28:
                    _start_fall(si, "A plain plank snapped under the load!")
                    return
            else:
                break_t = 0.0
            cart_y = DECK_Y + float(sag[si])
        else:
            cart_y = DECK_Y
        if cart_x >= W * 0.5 + half_span + 86.0:
            _crossing_done()
    elif state == "falling":
        cart_vy += 980.0 * delta
        cart_y += cart_vy * delta
        cart_x += 70.0 * delta
        cart_rot += delta * 1.9
        if cart_y >= H - 74.0:
            _splash()

func _splash() -> void:
    lives -= 1
    _burst(Vector2(cart_x, H - 66.0), Color(0.55, 0.85, 0.98), 34, -380.0)
    _sfx("bad", 0.75)
    if lives <= 0:
        state = "over"
        _update_hud()
        if ctx != null:
            ctx.end_game(false, "CART LOST IN THE CANYON RIVER")
        return
    state = "build"
    for i in range(sag.size()):
        sag[i] = 0.0
    _reset_cart()
    msg = "Splash! %d %s left - strengthen the bridge and retry." % [
        lives, "life" if lives == 1 else "lives"]
    msg_t = 3.0
    _update_hud()

func _crossing_done() -> void:
    var spare: int = budget - parts_used()
    var pts: int = 350 + cross_i * 150 + spare * 60
    _add(pts)
    _burst(Vector2(cart_x, DECK_Y - 60.0), Color(0.99, 0.85, 0.40), 30)
    _sfx("coin", 1.1)
    if cross_i + 1 >= CROSSINGS:
        state = "over"
        _add(lives * 120)
        _update_hud()
        if ctx != null:
            ctx.end_game(true, "ALL CANYONS CROSSED - MASTER BUILDER!")
        return
    state = "crossed"
    state_t = 1.8
    msg = "Crossing made! +%d points. A wider canyon awaits..." % pts
    msg_t = 2.8
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    delta = minf(delta, 0.05)
    if msg_t > 0.0:
        msg_t -= delta
    if flash_t > 0.0:
        flash_t -= delta
        if flash_t <= 0.0:
            press_flash = -1
    if state == "testing" or state == "falling":
        _step_cart(delta)
    elif state == "crossed":
        state_t -= delta
        cart_x += 60.0 * delta
        wheel_rot += delta * 3.0
        if state_t <= 0.0:
            _load_crossing(cross_i + 1)
            var data: Dictionary = CROSS_DATA[cross_i]
            msg = "%s: %d slots, %d parts. Build wisely!" % [
                String(data["name"]), slots.size(), budget]
            msg_t = 3.0
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 640.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 1.05:
            kept.append(d)
    particles = kept

func smoke_exercise() -> Dictionary:
    # Build the exact minimum-strength bridge, verify the strength and
    # budget checks pass, then clear it for the real game.
    for i in range(slots.size()):
        slots[i] = int(reqs[i])
    var ok: bool = bridge_ok() and parts_used() <= budget
    var used: int = parts_used()
    for i2 in range(slots.size()):
        slots[i2] = 0
    _update_hud()
    return {"ok": ok, "parts": used, "budget": budget,
        "crossing": cross_i + 1}

func _draw_cliff(left_side: bool) -> void:
    var edge: float = _span_left() if left_side else W * 0.5 + half_span
    var x0: float = 0.0 if left_side else edge
    var x1: float = edge if left_side else W
    # layered rock strata down to the river
    var strata: Array = [Color(0.86, 0.52, 0.32), Color(0.78, 0.44, 0.28),
        Color(0.68, 0.38, 0.26), Color(0.58, 0.33, 0.24),
        Color(0.48, 0.28, 0.22)]
    for i in range(5):
        var y0: float = DECK_Y + float(i) * 52.0
        var inset: float = float(i) * 16.0
        var rx0: float = x0 + (inset if not left_side else 0.0)
        var rx1: float = x1 - (inset if left_side else 0.0)
        rr(Rect2(rx0, y0, rx1 - rx0, 54.0), strata[i], 0)
    rr(Rect2(x0, DECK_Y - 16, x1 - x0, 18), Color(0.94, 0.66, 0.38), 0)
    # cracks and pebbles
    for i2 in range(7):
        var cx: float = x0 + 30.0 + float((i2 * 53) % maxi(int(x1 - x0 - 60.0), 1))
        var cy: float = DECK_Y + 44.0 + float(i2 % 4) * 52.0
        draw_line(Vector2(cx, cy), Vector2(cx + 16, cy + 30),
            Color(0, 0, 0, 0.28), 3.5)
        circ(Vector2(cx + 26, cy + 12), 5, Color(0, 0, 0, 0.22))
    # cactus and scrub on top
    var cactus_x: float = x0 + 56.0 if left_side else x1 - 64.0
    rr(Rect2(cactus_x - 9, DECK_Y - 84, 18, 70), Color(0.30, 0.62, 0.38), 9)
    rr(Rect2(cactus_x - 30, DECK_Y - 66, 14, 34), Color(0.30, 0.62, 0.38), 7)
    rr(Rect2(cactus_x - 30, DECK_Y - 66, 24, 13), Color(0.30, 0.62, 0.38), 6)
    rr(Rect2(cactus_x + 16, DECK_Y - 56, 14, 28), Color(0.34, 0.68, 0.42), 7)
    rr(Rect2(cactus_x + 6, DECK_Y - 56, 24, 13), Color(0.34, 0.68, 0.42), 6)
    circ(Vector2(cactus_x, DECK_Y - 90), 8, Color(0.97, 0.50, 0.55))
    for i3 in range(4):
        var gx: float = x0 + 120.0 + float(i3) * 44.0
        if gx < x1 - 16.0:
            draw_line(Vector2(gx, DECK_Y - 14), Vector2(gx - 7, DECK_Y - 34),
                Color(0.55, 0.62, 0.32), 3.5)
            draw_line(Vector2(gx, DECK_Y - 14), Vector2(gx + 7, DECK_Y - 32),
                Color(0.55, 0.62, 0.32), 3.5)

func _draw_cart() -> void:
    var base: Vector2 = Vector2(cart_x, cart_y)
    var cosr: float = cos(cart_rot)
    var sinr: float = sin(cart_rot)
    # helper points rotated around the deck contact point
    var pts: Array = []
    var local: Array = [Vector2(-52, -58), Vector2(52, -58), Vector2(44, -18),
        Vector2(-44, -18)]
    for lp in local:
        var v: Vector2 = lp
        pts.append(base + Vector2(v.x * cosr - v.y * sinr,
            v.x * sinr + v.y * cosr))
    var body: PackedVector2Array = PackedVector2Array()
    for p in pts:
        var pv: Vector2 = p
        body.append(pv)
    draw_colored_polygon(body, Color(0.30, 0.58, 0.72))
    # crate cargo
    var crate_c: Vector2 = base + Vector2(-6.0 * cosr + 84.0 * sinr,
        -6.0 * sinr - 84.0 * cosr)
    rr(Rect2(crate_c.x - 30, crate_c.y - 26, 60, 52),
        Color(0.78, 0.56, 0.32), 6)
    rr_outline(Rect2(crate_c.x - 30, crate_c.y - 26, 60, 52),
        Color(0.52, 0.36, 0.18), 6, 3)
    draw_line(crate_c + Vector2(-30, -26), crate_c + Vector2(30, 26),
        Color(0.52, 0.36, 0.18), 3.5)
    draw_line(crate_c + Vector2(30, -26), crate_c + Vector2(-30, 26),
        Color(0.52, 0.36, 0.18), 3.5)
    # driver with hat
    var head: Vector2 = base + Vector2(38.0 * cosr + 88.0 * sinr,
        38.0 * sinr - 88.0 * cosr)
    circ(head, 15, Color(0.96, 0.76, 0.58))
    rr(Rect2(head.x - 22, head.y - 16, 44, 8), Color(0.72, 0.48, 0.22), 4)
    rr(Rect2(head.x - 13, head.y - 28, 26, 14), Color(0.80, 0.55, 0.26), 5)
    circ(head + Vector2(6, -2), 2.6, Color(0.16, 0.12, 0.10))
    # wheels with spokes
    for wi in range(2):
        var wx: float = -34.0 if wi == 0 else 34.0
        var wc: Vector2 = base + Vector2(wx * cosr + 17.0 * sinr,
            wx * sinr - 17.0 * cosr)
        circ(wc, 18, Color(0.24, 0.18, 0.14))
        circ(wc, 12, Color(0.62, 0.44, 0.26))
        for s in range(3):
            var ang: float = wheel_rot + float(s) * PI / 3.0
            draw_line(wc - Vector2(cos(ang), sin(ang)) * 11.0,
                wc + Vector2(cos(ang), sin(ang)) * 11.0,
                Color(0.36, 0.25, 0.15), 3.5)
        circ(wc, 4.5, Color(0.30, 0.20, 0.12))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.99, 0.80, 0.55), Color(0.97, 0.62, 0.42))
    # sun, clouds, distant mesas
    circ(Vector2(W - 150, top_pad + 74), 44, Color(1.0, 0.92, 0.62))
    circ(Vector2(W - 150, top_pad + 74), 64, Color(1.0, 0.88, 0.55, 0.35))
    for i in range(4):
        var cx: float = fposmod(140.0 + float(i) * 330.0 + time * 9.0,
            W + 260.0) - 130.0
        var cy: float = top_pad + 52.0 + float(i % 2) * 44.0
        circ(Vector2(cx, cy), 30, Color(1, 1, 1, 0.75))
        circ(Vector2(cx + 38, cy + 6), 23, Color(1, 1, 1, 0.75))
        circ(Vector2(cx - 38, cy + 8), 21, Color(1, 1, 1, 0.70))
    var mesa_col: Color = Color(0.82, 0.50, 0.36, 0.75)
    rr(Rect2(60, DECK_Y - 150, 300, 150), mesa_col, 0)
    rr(Rect2(96, DECK_Y - 186, 228, 40), mesa_col, 0)
    rr(Rect2(W - 400, DECK_Y - 128, 330, 128), mesa_col, 0)
    rr(Rect2(W - 356, DECK_Y - 162, 242, 38), mesa_col, 0)
    rr(Rect2(W * 0.5 - 190, DECK_Y - 104, 380, 104),
        Color(0.86, 0.56, 0.40, 0.55), 0)
    # birds
    for i2 in range(3):
        var bx: float = 300.0 + float(i2) * 90.0 + sin(time * 0.7 + float(i2)) * 22.0
        var by: float = top_pad + 96.0 + float(i2) * 26.0
        var flap: float = sin(time * 7.0 + float(i2) * 2.0) * 6.0
        draw_line(Vector2(bx - 14, by + flap), Vector2(bx, by),
            Color(0.35, 0.24, 0.20), 3.5)
        draw_line(Vector2(bx, by), Vector2(bx + 14, by + flap),
            Color(0.35, 0.24, 0.20), 3.5)
    # canyon shadow + river
    rr(Rect2(_span_left(), DECK_Y, half_span * 2.0, H - DECK_Y),
        Color(0.42, 0.26, 0.22), 0)
    rr(Rect2(_span_left() - 30, H - 78, half_span * 2.0 + 60, 78),
        Color(0.24, 0.58, 0.72), 0)
    for i3 in range(9):
        var wx: float = _span_left() + 26.0 + float(i3) * half_span * 2.0 / 9.0
        var wob: float = sin(time * 3.4 + float(i3) * 1.7) * 5.0
        draw_line(Vector2(wx, H - 52 + wob * 0.4),
            Vector2(wx + 42, H - 52 + wob * 0.4),
            Color(0.75, 0.93, 1.0, 0.8), 4.0)
    # rock piers under the helped slots (req 1 away from the cliffs)
    for i4 in range(slots.size()):
        if int(reqs[i4]) == 1 and i4 > 0 and i4 < slots.size() - 1:
            var pcx: float = _span_left() + (float(i4) + 0.5) * _slot_w()
            var pier: PackedVector2Array = PackedVector2Array([
                Vector2(pcx - 20, DECK_Y + 8), Vector2(pcx + 20, DECK_Y + 8),
                Vector2(pcx + 40, H - 70), Vector2(pcx - 40, H - 70)])
            draw_colored_polygon(pier, Color(0.56, 0.38, 0.30))
            draw_line(Vector2(pcx - 8, DECK_Y + 60), Vector2(pcx + 4, H - 120),
                Color(0, 0, 0, 0.25), 4.0)
    _draw_cliff(true)
    _draw_cliff(false)
    # suspension towers on both rims + main cable arc
    var tower_l: Vector2 = Vector2(_span_left() - 8.0, DECK_Y - 168.0)
    var tower_r: Vector2 = Vector2(W * 0.5 + half_span + 8.0, DECK_Y - 168.0)
    for side in range(2):
        var tx: float = tower_l.x if side == 0 else tower_r.x
        rr(Rect2(tx - 11, DECK_Y - 168, 22, 168), Color(0.48, 0.34, 0.22), 5)
        draw_line(Vector2(tx - 11, DECK_Y - 120), Vector2(tx + 11, DECK_Y - 60),
            Color(0.34, 0.24, 0.16), 5.0)
        draw_line(Vector2(tx + 11, DECK_Y - 120), Vector2(tx - 11, DECK_Y - 60),
            Color(0.34, 0.24, 0.16), 5.0)
        circ(Vector2(tx, DECK_Y - 176), 10, Color(0.99, 0.80, 0.38))
    var prev_cable: Vector2 = tower_l
    for seg in range(1, 25):
        var t: float = float(seg) / 24.0
        var cp: Vector2 = tower_l.lerp(tower_r, t)
        cp.y += sin(t * PI) * 96.0
        draw_line(prev_cable, cp, Color(0.30, 0.24, 0.20, 0.85), 4.0)
        prev_cable = cp
    # deck slots
    for i5 in range(slots.size()):
        var sr: Rect2 = _slot_rect(i5)
        var deck: Rect2 = Rect2(sr.position.x + 3, DECK_Y - 12 + float(sag[i5]),
            sr.size.x - 6, 24)
        var st: int = int(slots[i5])
        if st == 0:
            var ghost: Color = Color(1, 1, 1, 0.30)
            if press_flash == i5:
                ghost = Color(1, 1, 1, 0.55)
            rr_outline(Rect2(sr.position.x + 6, DECK_Y - 34, sr.size.x - 12, 68),
                ghost, 12, 3)
            txt("+", sr.get_center().x, DECK_Y + 16, 44,
                Color(1, 1, 1, 0.55), 60)
        else:
            rr(Rect2(deck.position.x, deck.position.y + 5, deck.size.x, 24),
                Color(0, 0, 0, 0.35), 7)
            rr(deck, Color(0.74, 0.53, 0.31), 7)
            rr(Rect2(deck.position.x, deck.position.y, deck.size.x, 8),
                Color(0.88, 0.66, 0.40), 4)
            for g in range(3):
                var gx: float = deck.position.x + 14.0 + float(g) * (deck.size.x - 28.0) / 2.0
                draw_line(Vector2(gx, deck.position.y + 14),
                    Vector2(gx + 18, deck.position.y + 14),
                    Color(0.52, 0.36, 0.18, 0.7), 3.0)
                circ(Vector2(gx, deck.position.y + 6), 3,
                    Color(0.40, 0.28, 0.16))
            if st == 2:
                # hangers from the main cable down to this slot
                for hside in range(2):
                    var hx: float = deck.position.x + 10.0 if hside == 0 \
                        else deck.position.x + deck.size.x - 10.0
                    var ht: float = clampf((hx - tower_l.x) /
                        maxf(tower_r.x - tower_l.x, 1.0), 0.0, 1.0)
                    var top_y: float = tower_l.y + sin(ht * PI) * 96.0
                    draw_line(Vector2(hx, top_y), Vector2(hx, deck.position.y),
                        Color(0.25, 0.20, 0.18), 4.5)
                    circ(Vector2(hx, deck.position.y + 2), 5,
                        Color(0.99, 0.80, 0.38))
        # load pips under the slot
        var pip_y: float = DECK_Y + 44.0
        for pip in range(int(reqs[i5])):
            var px: float = sr.get_center().x + (float(pip) - float(int(reqs[i5]) - 1) * 0.5) * 26.0
            var ok_pip: bool = slot_holds(i5)
            var pc2: Color = Color(0.42, 0.92, 0.52) if ok_pip \
                else Color(0.99, 0.62, 0.30)
            circ(Vector2(px, pip_y), 9, pc2)
            ring(Vector2(px, pip_y), 9, Color(0.30, 0.18, 0.10, 0.8), 2.5)
    if state == "build":
        txt("load pips: 1 = plank holds, 2 = needs a cable", W * 0.5,
            DECK_Y + 84, 24, Color(1, 1, 1, 0.92), 760)
    _draw_cart()
    # top info: crossing name, parts gauge, lives as spare wheels
    var data: Dictionary = CROSS_DATA[cross_i]
    txt(String(data["name"]), W * 0.5, top_pad + 40, 34,
        Color(0.42, 0.22, 0.12), 520)
    var gauge: Rect2 = Rect2(W * 0.5 - 200, top_pad + 54, 400, 26)
    rr(gauge, Color(0.30, 0.18, 0.12, 0.75), 13)
    var frac: float = clampf(float(parts_used()) / float(maxi(budget, 1)), 0.0, 1.0)
    if frac > 0.0:
        rr(Rect2(gauge.position.x, gauge.position.y, gauge.size.x * frac, 26),
            Color(0.45, 0.88, 0.55) if parts_used() < budget else Color(0.99, 0.70, 0.32), 13)
    txt("PARTS %d/%d" % [parts_used(), budget], W * 0.5, top_pad + 74, 23,
        Color.WHITE, 380)
    for h in range(maxi(lives, 0)):
        var hp: Vector2 = Vector2(56.0 + float(h) * 52.0, top_pad + 52.0)
        circ(hp, 21, Color(0.26, 0.20, 0.16))
        circ(hp, 13, Color(0.78, 0.58, 0.34))
        circ(hp, 5, Color(0.36, 0.26, 0.16))
    txt("CROSSING %d/3" % (cross_i + 1), W - 140, top_pad + 62, 30,
        Color(0.42, 0.22, 0.12), 260)
    # buttons
    var cb: Rect2 = _clear_rect()
    var cc: Color = Color(0.55, 0.42, 0.34) if state == "build" else Color(0.45, 0.38, 0.34)
    if press_flash == 91:
        cc = Color(0.72, 0.56, 0.44)
    rr(Rect2(cb.position.x, cb.position.y + 6, cb.size.x, cb.size.y),
        Color(0, 0, 0, 0.35), 20)
    rr(cb, cc, 20)
    rr_outline(cb, Color(1, 1, 1, 0.75), 20, 3)
    txt("CLEAR", cb.get_center().x, cb.get_center().y + 16, 42,
        Color.WHITE, cb.size.x - 16.0)
    var tb: Rect2 = _test_rect()
    var tc: Color = Color(0.24, 0.70, 0.40) if state == "build" else Color(0.40, 0.52, 0.44)
    if press_flash == 90:
        tc = Color(0.38, 0.86, 0.52)
    rr(Rect2(tb.position.x, tb.position.y + 6, tb.size.x, tb.size.y),
        Color(0, 0, 0, 0.35), 20)
    rr(tb, tc, 20)
    rr_outline(tb, Color(0.80, 1.0, 0.85, 0.9), 20, 3)
    txt("TEST BRIDGE" if state == "build" else "ROLLING...",
        tb.get_center().x, tb.get_center().y + 16, 42,
        Color.WHITE, tb.size.x - 16.0)
    if state == "crossed":
        rr(Rect2(W * 0.5 - 310, H * 0.30, 620, 110),
            Color(0.24, 0.14, 0.10, 0.95), 20)
        rr_outline(Rect2(W * 0.5 - 310, H * 0.30, 620, 110),
            Color(0.99, 0.82, 0.42), 20, 4)
        txt("CROSSING MADE!", W * 0.5, H * 0.30 + 54, 48,
            Color(0.99, 0.88, 0.50), 580)
        txt("The cart and cargo are safe", W * 0.5, H * 0.30 + 92, 27,
            Color.WHITE, 580)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 1.05
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(230, H - 42, W - 460, 38)
    rr(pill, Color(0.26, 0.15, 0.10, 0.94), 12)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Spare parts earn bonus points. Cables never snap."
    txt(line, W * 0.5, H - 16, 23, Color.WHITE, W - 500.0)
